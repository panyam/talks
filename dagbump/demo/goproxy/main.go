// goproxy serves Go modules from local bare git repos over the module proxy
// protocol, so the dagbump demo never touches proxy.golang.org or GitHub.
// Module demo.dagbump.dev/<repo>/<dir> lives in <remotes>/<repo>.git, and
// its version vX is the tag vX (root) or <dir>/vX.
package main

import (
	"bytes"
	"encoding/json"
	"flag"
	"log"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"golang.org/x/mod/module"
	"golang.org/x/mod/semver"
	modzip "golang.org/x/mod/zip"
)

const host = "demo.dagbump.dev/"

func main() {
	addr := flag.String("addr", "127.0.0.1:3333", "listen address")
	remotes := flag.String("remotes", "", "folder holding <repo>.git bare repos")
	flag.Parse()
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if err := serve(w, r, *remotes); err != nil {
			log.Printf("%s: %v", r.URL.Path, err)
			http.Error(w, err.Error(), http.StatusNotFound)
		}
	})
	log.Printf("serving %s* from %s on %s", host, *remotes, *addr)
	log.Fatal(http.ListenAndServe(*addr, nil))
}

func serve(w http.ResponseWriter, r *http.Request, remotes string) error {
	escPath, rest, ok := strings.Cut(strings.TrimPrefix(r.URL.Path, "/"), "/@")
	if !ok {
		return errf("not a proxy path")
	}
	path, err := module.UnescapePath(escPath)
	if err != nil {
		return err
	}
	if !strings.HasPrefix(path, host) {
		return errf("not a demo module")
	}
	repo, dir, _ := strings.Cut(strings.TrimPrefix(path, host), "/")
	git := filepath.Join(remotes, repo+".git")
	prefix := ""
	if dir != "" {
		prefix = dir + "/"
	}
	if rest == "latest" {
		vs, err := versions(git, prefix)
		if err != nil || len(vs) == 0 {
			return errf("no versions")
		}
		return info(w, git, prefix, vs[len(vs)-1])
	}
	file, ok := strings.CutPrefix(rest, "v/")
	if !ok {
		return errf("bad path")
	}
	if file == "list" {
		vs, err := versions(git, prefix)
		if err != nil {
			return err
		}
		w.Write([]byte(strings.Join(vs, "\n") + "\n"))
		return nil
	}
	ext := filepath.Ext(file)
	v, err := module.UnescapeVersion(strings.TrimSuffix(file, ext))
	if err != nil {
		return err
	}
	tag := prefix + v
	if _, err := run(git, "rev-parse", "-q", "--verify", "refs/tags/"+tag); err != nil {
		return errf("no tag " + tag)
	}
	switch ext {
	case ".info":
		return info(w, git, prefix, v)
	case ".mod":
		out, err := run(git, "show", tag+":"+prefix+"go.mod")
		if err != nil {
			return err
		}
		w.Write(out)
		return nil
	case ".zip":
		return zipTag(w, path, v, git, tag, dir)
	}
	return errf("bad file")
}

// zipTag extracts the tag's tree with git archive and zips the module's folder.
func zipTag(w http.ResponseWriter, path, v, git, tag, dir string) error {
	tmp, err := os.MkdirTemp("", "goproxy-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	tar, err := run(git, "archive", "--format=tar", tag)
	if err != nil {
		return err
	}
	x := exec.Command("tar", "-x", "-C", tmp)
	x.Stdin = bytes.NewReader(tar)
	if out, err := x.CombinedOutput(); err != nil {
		return errf(string(out))
	}
	return modzip.CreateFromDir(w, module.Version{Path: path, Version: v}, filepath.Join(tmp, dir))
}

func versions(git, prefix string) ([]string, error) {
	out, err := run(git, "tag", "-l", prefix+"v*")
	if err != nil {
		return nil, err
	}
	var vs []string
	for _, t := range strings.Fields(string(out)) {
		if v := strings.TrimPrefix(t, prefix); semver.IsValid(v) && !strings.Contains(v, "/") {
			vs = append(vs, v)
		}
	}
	semver.Sort(vs)
	return vs, nil
}

func info(w http.ResponseWriter, git, prefix, v string) error {
	out, err := run(git, "log", "-1", "--format=%cI", prefix+v)
	if err != nil {
		return err
	}
	return json.NewEncoder(w).Encode(map[string]string{"Version": v, "Time": strings.TrimSpace(string(out))})
}

func run(git string, args ...string) ([]byte, error) {
	cmd := exec.Command("git", append([]string{"-C", git}, args...)...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		return nil, errf(strings.TrimSpace(stderr.String()))
	}
	return out, nil
}

type errf string

func (e errf) Error() string { return string(e) }

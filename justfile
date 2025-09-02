local_bin := absolute_path("./.bin")

version := env_var_or_default("VERSION", "dev")

_default:
    @just --list

run *args:
    @-docker rmi {{ oci_repo }}:dev
    docker build -f ./Dockerfile -t {{ oci_repo }}:dev .
    docker run -ti --rm -v `pwd`:/pwd {{ oci_repo }}:dev /sqlite-backupper {{ args }}

go_ldflags := env_var_or_default("GO_LDFLAGS", "")
go_buildflags := env_var_or_default("GO_BUILD_FLAGS", "-trimpath")

build:
    go build -ldflags="{{go_ldflags}}" {{ go_buildflags }} -o build/sqlite-backupper .

oci_repo          := env_var_or_default("OCI_REPO", "ghcr.io/robinthrift/sqlite-backupper")
oci_platforms     := env_var_or_default("OCI_PLATFORMS", "linux/amd64,linux/arm64")
docker_cmd        := env_var_or_default("DOCKER_CMD", "buildx build")
docker_extra_args := env_var_or_default("DOCKER_EXTRA_ARGS", "")
build-oci-image:
    docker {{ docker_cmd }} \
        --build-arg="VERSION={{ version }}" \
        --platform="{{ oci_platforms }}" \
        {{ docker_extra_args }} \
        -f ./Dockerfile \
        -t {{ oci_repo }}:{{ replace_regex(version, "^v", "") }} .


export_report := env_var_or_default("EXPORT_REPORT", "false")
go_test_reporter := env("GO_TEST_REPORTER", "pkgname-and-test-fails")
test *flags="-v -failfast -timeout 15m ./...": (_install-tool "gotestsum")
    {{ local_bin }}/gotestsum \
        {{ if export_report == "true" { "--junitfile 'tests.junit.xml' --junitfile-project-name 'go.robinthrift.com/sqlite-backupper' --junitfile-hide-empty-pkg" } else { "" } }} \
        --format {{ go_test_reporter }} \
        --format-hide-empty-pkg \
        -- {{ go_buildflags }} {{ flags }}


test-watch *flags="-v -failfast -timeout 15m ./...": (_install-tool "gotestsum")
    {{ local_bin }}/gotestsum --format dots-v2 --format-hide-empty-pkg --watch -- {{ go_buildflags }} {{ flags }}

go_lint_reporter := env("GO_LINT_REPORTER", "")
lint: (_install-tool "golangci-lint")
    {{ local_bin }}/golangci-lint run {{ go_lint_reporter }} --fix ./...

fmt:
    @go fmt ./...

clean:
    rm -rf build
    go clean -cache

# generate a release with the given tag
release tag:
    just changelog {{tag}}
    git add CHANGELOG
    git commit -m "Releasing version {{tag}}"
    git tag {{tag}}
    git push
    git push origin {{tag}}

# generate a changelog using https://github.com/orhun/git-cliff
changelog tag: (_install-tool "git-cliff")
    git-cliff --config CHANGELOG/cliff.toml -o CHANGELOG/CHANGELOG-{{tag}}.md --unreleased --tag {{ tag }} 
    echo "- [CHANGELOG-{{tag}}.md](./CHANGELOG-{{tag}}.md)" >> CHANGELOG/README.md


_install-tool tool:
    @.scripts/install_tool.sh {{ local_bin }} {{ tool }}

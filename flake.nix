{
  description = "Development environment for daemonsetlink-operator";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";
  };

  outputs = { nixpkgs, systems, ... }:
    let
      eachSystem = nixpkgs.lib.genAttrs (import systems);
    in {
      devShells = eachSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};

          runCi = pkgs.writeShellApplication {
            name = "run-ci";
            runtimeInputs = with pkgs; [
              actionlint
              bash
              coreutils
              diffutils
              gawk
              gnugrep
              gnumake
              go
              golangci-lint
              govulncheck
              kubernetes-helm
            ];
            text = ''
              echo "==> Checking Go formatting"
              UNFORMATTED=$(gofmt -l .)
              if [ -n "$UNFORMATTED" ]; then
                echo "Unformatted Go files:"
                echo "$UNFORMATTED"
                exit 1
              fi

              echo "==> Running go vet"
              go vet ./...

              echo "==> Running golangci-lint"
              golangci-lint run

              echo "==> Running tests"
              make test

              echo "==> Running govulncheck"
              govulncheck ./...

              echo "==> Linting Helm chart"
              helm lint charts/daemonsetlink-operator
              helm template dslink-local charts/daemonsetlink-operator > /dev/null

              echo "==> Checking CRD sync"
              make check-crd-sync

              echo "==> Linting GitHub Actions workflows"
              actionlint

              echo "All local CI checks passed."
            '';
          };
        in {
          default = pkgs.mkShellNoCC {
            packages = with pkgs; [
              # Go toolchain and dev tools
              go
              gopls
              delve
              golangci-lint
              govulncheck
              gotestsum

              # Kubernetes and Helm tools
              kubectl
              kubernetes-helm
              kustomize
              kubernetes-controller-tools

              # CI, hooks, and utilities
              actionlint
              gnumake
              lefthook
              yq-go

              # Packaged helper commands
              runCi
            ];
          };
        }
      );
    };
}

-- Mason packages to have on every machine (LazyVim installs the missing ones).
return {
  {
    "mason-org/mason.nvim",
    opts = {
      ensure_installed = {
        "basedpyright", -- Fork of the Pyright static type checker for Python, with extra Pylance features.
        "bash-language-server", -- A language server for Bash.
        "biome", -- Toolchain of the web.
        "black", -- Black, the uncompromising Python code formatter.
        "clangd", -- clangd understands your C++ code and adds smart features to your editor: code completion, compile errors, go-to-definition and more.
        "cmakelang", -- Language tools for cmake (format, lint, etc).
        "cmakelint", -- cmakelint parses CMake files and reports style issues.
        "codelldb", -- A native debugger based on LLDB.
        "debugpy", -- An implementation of the Debug Adapter Protocol for Python.
        "delve", -- Delve is a debugger for the Go programming language.
        "django-language-server", -- A language server for the Django web framework
        "django-template-lsp", -- A language server for Django templates.
        "djlint", -- HTML Template Linter and Formatter.
        "docker-compose-language-service", -- A language server for Docker Compose.
        "dockerfile-language-server", -- A language server for Dockerfiles powered by Node.js, TypeScript, and VSCode technologies.
        "gofumpt", -- A stricter gofmt.
        "goimports", -- A golang formatter which formats your code in the same style as gofmt and additionally updates your Go import lines, adding missing ones and removing unreferenced ones.
        "golangci-lint", -- golangci-lint is a fast Go linters runner.
        "gopls", -- gopls (pronounced "Go please") is the official Go language server developed by the Go team.
        "hadolint", -- Dockerfile linter, validate inline bash, written in Haskell.
        "html-lsp", -- Language Server Protocol implementation for HTML.
        "isort", -- isort is a Python utility / library to sort imports alphabetically.
        "js-debug-adapter", -- The VS Code JavaScript debugger.
        "json-lsp", -- Language Server Protocol implementation for JSON.
        "lua-language-server", -- A language server that offers Lua language support - programmed in Lua.
        "markdown-toc", -- API and CLI for generating a markdown TOC (table of contents) for a README or any markdown files.
        "markdownlint-cli2", -- A fast, flexible, configuration-based command-line interface for linting Markdown/CommonMark files with the markdownlint library
        "marksman", -- Markdown LSP server providing completion, cross-references, diagnostics, and more.
        "neocmakelsp", -- CMake LSP implementation based on Tower and Tree-sitter.
        "prettier", -- Prettier is an opinionated code formatter.
        "pyright", -- Static type checker for Python.
        "ruff", -- An extremely fast Python linter and code formatter, written in Rust.
        "shellcheck", -- ShellCheck, a static analysis tool for shell scripts.
        "shfmt", -- A shell formatter (sh/bash/zsh/mksh).
        "sqlfluff", -- SQLFluff is a dialect-flexible and configurable SQL linter.
        "stylelint", -- A mighty CSS linter that helps you avoid errors and enforce conventions.
        "stylua", -- An opinionated Lua code formatter.
        "svelte-language-server", -- A language server (implementing the language server protocol) for Svelte.
        "tailwindcss-language-server", -- Language Server Protocol implementation for Tailwind CSS.
        "taplo", -- A versatile, feature-rich TOML toolkit.
        "terraform-ls", -- Terraform Language Server.
        "texlab", -- An implementation of the Language Server Protocol for LaTeX.
        "tflint", -- A Pluggable Terraform Linter.
        "trivy", -- Find vulnerabilities, misconfigurations, secrets, SBOM in containers, Kubernetes, code repositories, clouds and more.
        "vtsls", -- LSP wrapper around the TypeScript extension bundled with VSCode.
        "vue-language-server", -- ⚡ Explore high-performance tooling for Vue.
        "yaml-language-server", -- Language Server for YAML Files.
        "yamllint", -- Linter for YAML files. yamllint does not only check for syntax validity, but for weirdnesses like key repetition and cosmetic problems such as lines length, trailing spaces, indentation, etc.
      },
    },
  },
}

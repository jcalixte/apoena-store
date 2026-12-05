# Apoena Store dev tasks — run `just` to list them.

tap := env_var_or_default("STORE_TAP", justfile_directory() / ".." / "homebrew-tap")

_default:
    @just --list

# Format and the pure rules.
test:
    swift format lint --strict --recursive Sources Tests Package.swift
    swift test

# "build/Apoena Store.app", signed with whatever identity this keychain holds.
build:
    ./scripts/build.sh debug

# Build and open the app.
run: build
    open "build/Apoena Store.app"

# Resources/AppIcon.icns from Resources/AppIcon.svg. Commit both.
icon:
    ./scripts/icon.sh

# Signed with the Developer ID, notarized, stapled, zipped.
release:
    ./scripts/release.sh

# Bump Info.plist, build, notarize, tag, release, cask: `just publish 0.1.0`.
publish version notes="":
    STORE_TAP="{{tap}}" ./scripts/publish.sh {{version}} {{notes}}

# The half after the zip, for a release whose notarization outlived the wait.
ship version notes="":
    STORE_TAP="{{tap}}" ./scripts/publish.sh --ship-only {{version}} {{notes}}

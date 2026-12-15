# Releasing

A release is one zip, `dui-<tag>.zip`: `dui/` with the library and shaders of every platform (macOS arm64, Linux x86_64 and arm64, Windows x64). The tag names it as is: `v1.2.0` gives `dui-v1.2.0.zip`.

## Cut one

```sh
git tag v1.2.0
git push origin v1.2.0
```

CI (`.github/workflows/ci.yml`) builds and tests each platform, merges their libraries into the zip (`scripts/dist.nu --all`), builds `examples/todo` against it on Linux (`scripts/check-zip.nu`) and attaches it, and each platform's `libdui_*` library alone, to the tag's GitHub Release, creating the release if there isn't one. Every CI run also keeps its zip as the `dui-zip` artifact: `gh run download <run> -n dui-zip`.

## Build one on this Mac

`mise run dist` zips the libraries `dui/` has, and when some are missing names the zip after the platforms it covers and lists the others. To have them all:

```sh
mise run deps                                   # macOS arm64
tests/linux/linux.nu nu deps/build.nu           # Linux arm64
tests/linux/linux.nu --amd64 nu deps/build.nu   # Linux x86_64, emulated: slow
tests/linux/linux.nu nu scripts/spirv.nu        # the SPIR-V shaders
tests/windows/vm.nu nu deps/build.nu            # Windows x64, in the VM
scp -i ~/.ssh/doui_win "doui@$(/Applications/UTM.app/Contents/MacOS/utmctl ip-address doui-win | head -1):C:/dui/dui/libdui_windows_amd64.lib" dui/
scripts/dist.nu --version v1.2.0 --all          # fails if a platform is missing
```

## Check one

`scripts/check-zip.nu <zip>` unpacks it into a new project as `libs/dui` and builds `examples/todo` there for this machine, as an app would. For Linux, run it in Docker: `tests/linux/linux.nu nu scripts/check-zip.nu <zip>`, and with `--amd64` for x86_64.

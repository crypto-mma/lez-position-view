# Third-party code

What this repository and its packages contain that others wrote, checked on 2026-12-24.

## In this repository

These start from someone else's files. Both sources are licensed under MIT or Apache-2.0,
Copyright © 2025-2026 Logos.

- From the `templates/ui-qml-backend` template of
  [logos-module-builder](https://github.com/logos-co/logos-module-builder) 0.4.0:
  `CMakeLists.txt`, `metadata.json`, `flake.nix`, the class header
  `src/stablecoin_position_backend.h`, and the frame of `src/qml/Main.qml` (ready check, scroll view
  and page header).
- From `tests/fixtures/standalone` of
  [logos-basecamp](https://github.com/logos-co/logos-basecamp) 0.4.2: `manifest.json` and
  `metadata.json` in `tests/wallet-opener/plugins/wallet_opener`.

Nothing else was copied.

## In the packages

`scripts/build.sh` compiles or copies these into the `.lgx` files. "Both" means
`stablecoin_position.lgx` and `stablecoin_module.lgx`.

| What | In | Licence | Copyright |
|---|---|---|---|
| [lez-programs](https://github.com/logos-blockchain/lez-programs) `22305f16`: `stablecoin_module` and the program crates it uses | `stablecoin_module.lgx`, and its interface file in both | MIT | Copyright (c) 2026 Logos Blockchain |
| [LEZ](https://github.com/logos-blockchain/logos-execution-zone) 0.4.1: `lee_core`, `clock_core`, `program_loader_core` | `stablecoin_module.lgx` | MIT | Copyright (c) 2025 Vac |
| [lez_core](https://github.com/logos-blockchain/logos-execution-zone-module) `c4a403de`: its interface file | both | MIT or Apache-2.0 | Copyright © 2025-2026 Logos |
| [logos-cpp-sdk](https://github.com/logos-co/logos-cpp-sdk) | both | MIT or Apache-2.0 | Copyright © 2025-2026 Logos |
| [logos-protocol](https://github.com/logos-co/logos-protocol), [logos-plugin-qt](https://github.com/logos-co/logos-plugin-qt) | both | **none stated** | |
| [logos-view-module](https://github.com/logos-co/logos-view-module), [logos-qt-sdk](https://github.com/logos-co/logos-qt-sdk) | `stablecoin_position.lgx` | **none stated** | |
| [OpenSSL](https://www.openssl.org) 3.5.1 | both | Apache-2.0 | Copyright (c) 1998-2025 The OpenSSL Project Authors, Copyright (c) 1995-1998 Eric A. Young, Tim J. Hudson |
| [Boost](https://www.boost.org) 1.87.0 | both | BSL-1.0 | Its authors |
| [JSON for Modern C++](https://github.com/nlohmann/json) 3.11.3 | both | MIT | Copyright (c) 2013-2022 Niels Lohmann |
| About 200 Rust crates in `libstablecoin_ffi` | `stablecoin_module.lgx` | MIT, Apache-2.0, ISC, BSD, Zlib and Unicode-3.0 | Their authors |

Qt and the C and C++ runtimes are not in the packages. Basecamp and the system provide them.

This lists the crates and their licences. It needs Cargo and a checkout of lez-programs at that
commit:

```sh
cargo tree --locked -p stablecoin_ffi -e normal --target aarch64-unknown-linux-gnu \
  --prefix none -f '{p} {l}' | sed 's/ (\*)$//' | sort -u
```

## Before giving the packages to anyone

**Don't attach the `.lgx` files to a release yet.** They carry no notices, and two things are open:

- The notices of the Rust crates aren't collected here or in the packages.
- `logos-protocol`, `logos-plugin-qt`, `logos-view-module` and `logos-qt-sdk` had no licence file on
  2026-12-24, at the revisions in `flake.lock` or at their latest commit. Logos would have to say how
  they may be passed on. Each repository has an open issue that asks for the files:
  [logos-protocol#1](https://github.com/logos-co/logos-protocol/issues/1),
  [logos-plugin-qt#1](https://github.com/logos-co/logos-plugin-qt/issues/1),
  [logos-view-module#1](https://github.com/logos-co/logos-view-module/issues/1) and
  [logos-qt-sdk#2](https://github.com/logos-co/logos-qt-sdk/issues/2). Other modules built with
  logos-module-builder link the same code.

## Licence texts

The Apache License 2.0 is in [LICENSE-APACHE](LICENSE-APACHE).

### MIT

This text applies to each MIT entry above, with its copyright line.

```
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Boost Software License 1.0

```
Boost Software License - Version 1.0 - August 17th, 2003

Permission is hereby granted, free of charge, to any person or organization
obtaining a copy of the software and accompanying documentation covered by
this license (the "Software") to use, reproduce, display, distribute,
execute, and transmit the Software, and to prepare derivative works of the
Software, and to permit third-parties to whom the Software is furnished to
do so, all subject to the following:

The copyright notices in the Software and this entire statement, including
the above license grant, this restriction and the following disclaimer,
must be included in all copies of the Software, in whole or in part, and
all derivative works of the Software, unless such copies or derivative
works are solely in the form of machine-executable object code generated by
a source language processor.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE, TITLE AND NON-INFRINGEMENT. IN NO EVENT
SHALL THE COPYRIGHT HOLDERS OR ANYONE DISTRIBUTING THE SOFTWARE BE LIABLE
FOR ANY DAMAGES OR OTHER LIABILITY, WHETHER IN CONTRACT, TORT OR OTHERWISE,
ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
```

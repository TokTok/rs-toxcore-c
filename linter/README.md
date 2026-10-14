# Linter

Rust style checker for TokTok projects.

## Usage

```python
load("//rs-toxcore-c/linter:defs.bzl", "rust_tokstyle")

rust_tokstyle(
    name = "tokstyle",
    testonly = True,
    deps = [":my_lib"],
)
```

Checks follow calls into dependencies that the linter also runs on.

## Checks

### `tokstyle::impure`

Checks that functions marked `#[cfg_attr(tokstyle, tokstyle::pure)]` and any
functions they call have no side effects such as file system, network, or clock
access. Effects passed in through `dyn` traits are allowed.

### `tokstyle::unbounded_growth`

Checks that every collection that peer input can grow has a size limit, such as
checking `self.peers.len()` before `self.peers.insert(...)`. Mark fields bounded
by something else with a reason like
`#[cfg_attr(tokstyle, tokstyle::bounded("one per friend"))]`. Tests are not
checked.

### `tokstyle::peer_panic`

Checks that peer input cannot make the program panic (out-of-bounds index,
integer overflow, division by zero, `unwrap`, or other panics). Peer data comes
from toxcore calls on a Tox instance, network sockets, or channels from
peer-handling code. Mark panics that cannot happen with
`#[cfg_attr(tokstyle, expect(tokstyle::peer_panic, reason = "..."))]` or
`clippy::expect_used`. Tests are not checked.

### `tokstyle::raw_id`

Checks that toxcore ids, such as friend and group numbers, are not made up or
used as plain numbers, as toxcore reuses them. Id types are marked
`#[cfg_attr(tokstyle, tokstyle::id)]`, and their own crate may make and unwrap
them. Tests are not checked.

### `tokstyle::scattered_decode`

Checks that each crate decodes peer text in one place so names, messages, and
topics are decoded the same way. Peer text is the raw bytes returned by toxcore
functions. Tests are not checked.

### `tokstyle::shown_secret`

Checks that no part of a secret is formatted (fields, raw bytes, or values built
from them), including through calls. Mark secret types with
`#[cfg_attr(tokstyle, tokstyle::secret)]`. Formatting the secret type itself is
allowed because the custom `Debug` impl controls the output.

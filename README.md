# armbian/linux — kernel.org linux-stable mirror

Exact GitHub mirror of the upstream **linux-stable** tree
(`git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git`) — every branch
(`master`, `linux-*.y`) and every tag.

One extra branch: **`mainline`** is Linus' master
(`git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git`). The `master`
of linux-stable lags it by days.

Kept in sync by [`.github/workflows/mirror-sync.yml`](.github/workflows/mirror-sync.yml)
and [`.github/mirror.sh`](.github/mirror.sh), every 15 minutes. A run compares
the ref lists first and pushes only the changed refs. Armbian builds point
`MAINLINE_MIRROR` here so kernels are fetched from a mirror we control, instead
of a third-party one whose branches lag.

The sync workflow lives on the **`armbian-mirror`** branch; all other branches
are upstream mirrors — do not commit to them.

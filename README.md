# A Lean 4 proof of the C604 prime-reciprocal bound

This repository preserves three kernel-checked Lean proofs for Goldbach task `L-goldbach-cut-c604707a57db7f10932a41b7`. The theorem bounds the sum of reciprocal primes for integers between $10^{12}$ and $10^{19}$, inclusive. [Primary Lean proof](lean/Conjectures/Cuts/Taskc604707a57db7f10932a41b7.lean)

$$
\sum_{\substack{p\le x\\p\ \mathrm{prime}}}\frac{1}{p}
\;\le\; \log(\log x)+M+\frac{6836\cdot 10^{-9}}{\log x}.
$$

Here $M=\gamma+\sum_{p\ \mathrm{prime}}(\log(1-1/p)+1/p)$, the Meissel–Mertens constant. [Frozen Lean statement](verification/FrozenC604.lean)

## Paper · 论文

**An Explicit Upper Bound for the Sum of Reciprocals of Primes.** The paper gives a short unconditional deduction from published estimates and explains the separate eight-window Lean proof. The declaration names, constants and certificate layout in the paper follow the [optimization baseline](versions/2159a0da/), whose source hash starts with `2159a0da`.

| Language | Paper | LaTeX source |
| --- | --- | --- |
| English | [Read PDF](paper/mertens-prime-reciprocals-c604-en.pdf) | [Source](paper/mertens-prime-reciprocals-c604-en.tex) |
| 中文 | [阅读 PDF](paper/mertens-prime-reciprocals-c604.pdf) | [源稿](paper/mertens-prime-reciprocals-c604.tex) |

## Verified versions

All three versions passed full Lean compilation, verification against the frozen statement, and local kernel replay. Each proof uses exactly `propext`, `Classical.choice`, `Quot.sound`.

| Version | Source SHA-256 | Lean source | Local verification records |
| --- | --- | --- | --- |
| **Primary (latest)** | `2602012e833191f5263bfcefdb37feb58094c91f4922675741eafa6e21bfa7d9` | [Source](lean/Conjectures/Cuts/Taskc604707a57db7f10932a41b7.lean) | [Compile](verification/compile.json) · [Frozen statement](verification/frozen.log) · [Phased replay](verification/replay-stages.log) |
| Optimization baseline | `2159a0dad0a29bf91cf80948af85c48e0beca194f9f066f2ab87de5ac8e1e381` | [Source](versions/2159a0da/lean/Conjectures/Cuts/Taskc604707a57db7f10932a41b7.lean) | [Compile](versions/2159a0da/verification/compile.json) · [Frozen statement](versions/2159a0da/verification/frozen.log) · [Native mixed replay verdict](versions/2159a0da/verification/replay.log) · [Replay timing](versions/2159a0da/verification/replay.json) |
| Early verified version | `cd0cfb8c800e985be7c2283a5b2e1c74ca4aaec79f7fc6b7efe2d099547d8f86` | [Source](versions/cd0cfb8c/lean/Conjectures/Cuts/Taskc604707a57db7f10932a41b7.lean) | [Compile and frozen statement record](versions/cd0cfb8c/verification/record.json) · [Phased replay](versions/cd0cfb8c/verification/replay-stages.log) |

The two archived proofs preserve their original source bytes. The early version's compilation and frozen-statement results come from its original run checkpoint. [Checksums for all three versions](SHA256SUMS)

## Primary version verification

Lean 4.36.0 compiled the proof on a Ryzen 5 5600 under Windows with `-j1 -M12000 --tstack=65536`. The frozen-statement check and phased kernel replay verified exactly the axioms `propext`, `Classical.choice`, and `Quot.sound`. The phased replay rechecked 6,880 declarations in the target's dependency closure.

| Check | Wall time | Record |
| --- | ---: | --- |
| Full compilation | 6,080.788 s | [compile.json](verification/compile.json) |
| Frozen statement and axioms | 18.647 s | [frozen.log](verification/frozen.log) |
| Phased kernel replay | 4,135.191 s | [Replay timing](verification/replay.json), [phase log](verification/replay-stages.log) |

The verified proof source contains 2,096,549 bytes with LF line endings. [SHA-256 checksum](SHA256SUMS)

## Reproduce the primary version

Run these commands in Bash from the root of this repository with Git, sha256sum, and Lean's `elan` toolchain manager available. The commands use a fresh checkout of the pinned Goldbach project. Its manifest locks Mathlib at `fc4f59e577feb1a4956671bc04ac18aaaf8cd842`. [Pinned Goldbach project](https://github.com/CGandGameEngineLearner/goldbach-proofs/tree/99902c2bc14b6f097f42b8fc63f0ecc4a78bc697/lean)

```bash
set -eu
sha256sum -c SHA256SUMS
artifact=$(pwd -P)
work=$(mktemp -d)
git -c core.longpaths=true clone --no-checkout https://github.com/CGandGameEngineLearner/goldbach-proofs.git "$work/goldbach-proofs"
git -C "$work/goldbach-proofs" -c core.longpaths=true checkout --detach 99902c2bc14b6f097f42b8fc63f0ecc4a78bc697
cd "$work/goldbach-proofs/lean"

lake exe cache get
lake build +Conjectures.Cuts.Task7beeddf299b6c1a134d9ee3f:olean \
  +Conjectures.Cuts.Taskc98e29c7c40440bfed306184:olean \
  +Conjectures.Goldbach.ZetaZeroCountExplicit:olean

module=Conjectures.Cuts.Taskc604707a57db7f10932a41b7
proof=Conjectures/Cuts/Taskc604707a57db7f10932a41b7.lean
lib=.lake/build/lib/lean
test ! -e "$proof"
mkdir -p "$lib/Conjectures/Cuts"
cp "$artifact/lean/$proof" "$proof"
lake env lean -j1 -M12000 --tstack=65536 --root=. -o "$lib/${proof%.lean}.olean" "$proof"

lake env lean -j1 -M12000 --tstack=65536 --root="$artifact/verification" \
  -o "$lib/FrozenC604.olean" "$artifact/verification/FrozenC604.lean"
lake env lean -j1 -M12000 --tstack=65536 "$artifact/verification/ValidateFrozenC604.lean"
lake env lean -j1 -M12000 --tstack=65536 --run "$artifact/verification/ReplayC604ByPhase.lean" \
  "$module" "$module" FrozenC604 FrozenC604.statement replay-stages.log
```

The final line of the generated replay log records the checked statement and its axioms.

## Upstream attribution

The task statement and community dependencies come from the Goldbach project. The upstream Apache 2.0 license is included for that material. [Goldbach project](https://github.com/CGandGameEngineLearner/goldbach-proofs) · [Upstream license](licenses/goldbach-proofs-Apache-2.0.txt)

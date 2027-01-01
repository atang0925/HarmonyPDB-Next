# Acknowledgment: our first external performance contribution

On December 29, 2026, [@dkfaubur645](https://github.com/dkfaubur645) and their research team contributed [PR #1](https://github.com/atang0925/HarmonyPDB-Next/pull/1), identifying blocking file I/O in book imports and replacing it with asynchronous operations. Their original commit `a335be14227f27e06f9070aeb923a4defa449ff8` is preserved in this branch's history.

This was a genuinely welcome New Year's surprise. Thank you for noticing this small project and taking the time to improve it!

The maintainer follow-up adds mutation exclusion, UI import guards, short-read/write rejection and best-effort cleanup after copy failure. The original contributor reported a successful API 26 build; the follow-up has not yet been compiled or tested on HarmonyOS. Before merging, test cancellation, repeated import, concurrent deletion, short I/O, storage failure, restart persistence and large-file responsiveness. Whole-file allocation and preference persistence failure recovery remain limitations.

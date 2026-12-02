<!--
PR title follows the commit rules in .agents/skills/contribution-flow/SKILL.md:
imperative observable outcome, no Conventional Commits type: prefix, ~70 chars max.
Example: Forward non-Rex file opens to saved macOS handlers
-->

## Summary

<!-- Explain why this change is needed and its observable outcome. -->

## Linked Issue

<!-- Replace with Closes #<number>, or remove if no Issue applies. -->

Closes #

## Verification

<!-- Commands run and key scenarios verified. -->

- [ ] Required local gate passes (`swiftc -typecheck main.swift` and `hk check --all`)
- [ ] Automated checks did not mutate macOS Launch Services bindings or `~/Applications/RexOpener.app`

## Checklist

- [ ] PR title describes the observable outcome and follows repository commit rules
- [ ] Branch is rebased onto latest `origin/main` and intermediate commits are squashed into clean, atomic commit(s) before merge
- [ ] No unrelated changes mixed in

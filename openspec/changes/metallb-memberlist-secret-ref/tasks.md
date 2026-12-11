## 1. metallb/

- [x] 1.1 Add `speaker.memberlistSecretRef`, make `memberlistKey` optional, require exactly one with `matchN` on a hidden sibling
- [x] 1.2 Hoist the rendered Secret and the `secretRef:` volume source into two guards; point `controller-role`'s `resourceNames` at the effective Secret name
- [x] 1.3 Document both sources, an example and the move in `README.md` and `DEPLOYMENT_NOTES.md`
- [x] 1.4 Render version 3.0.2 and this tree with the same values and compare; render the reference and the invalid cases
- [x] 1.5 `task check` green; `opm module publish ./metallb --dry-run` refuses only the published 3.0.2 tag and says GO in a throwaway clone at 3.1.0

## 2. Durable decisions

- [x] 2.1 Add the additive variant of "Secrets by reference" to `DESIGN_PATTERNS.md` and the key sources to `metallb/DEPLOYMENT_NOTES.md`
- [x] 2.2 `task check` green

// Package identity is the single source of this module's path and version
// (core #IdentityPackage). It sits at the bottom of the module's import graph
// — no intra-module imports, no core import; validation is external (a
// publishing tool unifies this package against core's #IdentityPackage).
package identity

// ModulePath is the module's complete CUE module path, major suffix included
// — byte-identical to cue.mod's `module:` field. Major v2: the legacy v0
// train publishes opmodel.dev/modules/seafile at major v0, the v1 train never
// published it, and this line published major v1 before a removed `#config`
// field moved it to v2. The move to catalog 5 moved it to v3 (cross-train
// major separation).
ModulePath: "opmodel.dev/modules/seafile@v3"

// Version is the module's bare SemVer; its major must agree with ModulePath's.
// A concrete literal, never a defaulted disjunction: the kernel's loader gate
// requires a value, and core's #IdentityPackage (which publish unifies this
// package against) supplies the SemVer constraint.
Version: "3.0.0"

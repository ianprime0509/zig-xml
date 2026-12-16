import Lake
open Lake DSL

package xml_verification where
  leanOptions := #[⟨`warningAsError, true⟩]

require zean from "/tmp/zean-lake"

@[default_target] lean_lib XmlChars where
  srcDir := "lean"

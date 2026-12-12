# Width correction

The frozen README's prose says Game is65 bytes. Actual captured typed inventory
and canonical layout give **64 bytes**. The newer counter refinement uses64.
Counter offset58 and history offsets18/38 are unchanged; index10 still writes
bytes58–59, overlapping count/turn while remaining inside the whole object.
The archived original is retained with its original hash; no allocation proof
was authorized by either checkpoint. See ../counter-access-prototype/README.md.

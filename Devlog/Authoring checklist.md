## Authoring checklist

1. Import mesh; orient so **edge → −X**, **back → +X**, **left → +Z**, **right → −Z** (or bake that into the mesh and leave part at identity).
2. Place **Grip** `Attachment` at the handle; axial basis on the attachment (`Axis` / `SecondaryAxis`) should match **how the hand grips** vs this table — usually tuned in rest pose with the rig.
3. After changes, re-run **`SnapSwordToLeftHand-CommandBar`** (or your DCC plugin) and verify **Motor6D C0/C1** still match the bind pose.
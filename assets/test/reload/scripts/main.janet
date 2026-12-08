# Hot-reload fixture main (engine suite, docs/scripting.md): imports a
# module and registers one scene. A reload re-evaluates this file —
# register! must succeed again after the engine's scene teardown.
(import dep)

(defn world-update [_arg]
  (fbl.draw/text!
    (string "reload fixture: dep/value = " (dep/value))
    12 12 16 [20 20 20]))

(fbl.scene/register! {:world {:update world-update}})
(fbl.scene/switch! :world)

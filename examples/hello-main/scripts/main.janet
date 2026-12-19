# Thin main over the shared
# harness. Boots the engine, exercises the fbl.input / fbl.render
# bridge; other namespaces report not-yet-bound errors.
#
# The engine binds the fbl.<ns> members at boot (no import needed at
# runtime); the import is for editor static resolution — it points at
# scripts/lib/fbl/input.janet with the generated docstrings.
(import fbl/input :as fbl.input)
(import fbl/render :as fbl.render)
(import fbl/keys :as fbl.keys)

# Game cfuns come from the host setup hook (examples/hello-main/main.zig).
(hello/log "boot ok")

# Bindings are data configured once through the protocol.
(fbl.input/configure! {:key->action {fbl.keys/escape :quit fbl.keys/space :shoot}})

(print "hello-main boot ok: janet " janet/version)
(print (string "stats: " (fbl.render/stats)))

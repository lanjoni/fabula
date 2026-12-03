# Phase 4 session 1 gate (docs/roadmap.md): thin main over the shared
# host harness. Boots the engine, exercises the fbl.input / fbl.render
# bridge; all other namespace calls are stub-errors until their sessions.

# Bindings are data configured once through the protocol.
(fbl.input/configure {:key->action {27 :quit 32 :shoot}})

(print "hello-main boot ok: janet " janet/version)
(print (string "stats: " (fbl.render/stats)))

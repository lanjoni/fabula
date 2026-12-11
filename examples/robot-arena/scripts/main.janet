(import entities/enemy :as enemy)
(import scenes/arena :as arena)
(import scenes/debug :as debug)
(import scenes/hud :as hud)
(import scenes/round :as round)
(import scenes/settings :as settings)
(import fbl/input :as fbl.input)
(import fbl/scene :as fbl.scene)

(def round-state @{})
(def tuning @{:walk-speed 4.2 :agent-speed 2.6 :punch-reach 2.15 :knockback 26})
(var arena-light nil)
(var debug-active false)
(var settings-active false)

# Key map uses raw raylib key codes: 87/65/83/68 WASD, 32 Space,
# 82 R, 66 B, 71 G, digits 48-52 for the settings menu.
(fbl.input/configure!
  {:key->action {87 :forward 65 :left 83 :back 68 :right 32 :jump 82 :restart 66 :debug 71 :settings
                 49 :res-25 50 :res-50 51 :res-100 52 :res-200
                 45 :fps-down 61 :fps-up}
   :button->action {0 :punch}})
(fbl.scene/register!
  {:arena {:create (fn [] (set arena-light (arena/create! enemy/radius)))
           :update (fn [_] (arena/draw!))
           :destroy (fn [] (arena/destroy! arena-light))}
   :round {:depends [:arena]
           :create (fn [] (round/create! round-state))
           :update (fn [frame] (round/update! round-state (frame :delta) tuning))
           :destroy (fn [] (round/destroy! round-state))}
   :hud {:depends [:round]
         :update (fn [_]
                   (hud/draw! round-state)
                   (when (fbl.input/just-pressed? :debug)
                     (if debug-active (fbl.scene/pop!) (fbl.scene/push! :debug)))
                   (when (fbl.input/just-pressed? :settings)
                     (if settings-active (fbl.scene/pop!) (fbl.scene/push! :settings))))}
   :settings {:depends [:round]
              :create (fn [] (set settings-active true))
              :update (fn [_] (settings/draw!) (settings/input!))
              :destroy (fn [] (set settings-active false))}
   :debug {:depends [:round]
           :create (fn [] (set debug-active true))
           :update (fn [_] (debug/draw! round-state tuning))
           :destroy (fn [] (set debug-active false))}}
  {:start-only [:arena :round :hud]})




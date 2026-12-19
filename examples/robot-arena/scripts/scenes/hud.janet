(import entities/player :as player)
(import scenes/arena :as arena)
(import ui :as ui)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)

(def- hud-color [232 244 246])
(def- muted-color [170 190 205])
(def- score-color [255 210 140])
(def- panel-color [12 20 28 200])
(def- panel-border [72 102 121])
(def- win-color [147 241 183])
(def- lose-color [255 146 128])

(defn create!
  "Load the HUD's font and UI scale resources."
  []
  (ui/load!))

(defn destroy!
  "Release the HUD's font and reset the UI scale."
  []
  (ui/unload!))

(defn draw!
  "Draw the round score, controls, result, and reticle."
  [state]
  (let [health ((fbl.ent/data (state :player)) :health)]
    (fbl.draw/rectangle! [16 12 860 116] panel-color)
    (fbl.draw/rectangle-wires! [16 12 860 116] panel-border)
    (ui/draw-text! (string "Health  " health "/" player/max-health) 30 20 24 hud-color)
    (ui/draw-text! (string "Score  " (state :score) "/" (length arena/spawns)) 30 52 24 score-color)
    (ui/draw-text! "WASD Move   Space Jump   Left click Punch   P Pause   R Restart   B Debug   G Graphics"
                   30 86 16 muted-color)
    (case (state :result)
      :won (do
             (fbl.draw/rectangle! [16 140 470 46] panel-color)
             (fbl.draw/rectangle-wires! [16 140 470 46] win-color)
             (ui/draw-text! "Arena cleared. Press R to play again." 30 152 22 win-color))
      :lost (do
              (fbl.draw/rectangle! [16 140 470 46] panel-color)
              (fbl.draw/rectangle-wires! [16 140 470 46] lose-color)
              (ui/draw-text! "Robot down. Press R to play again." 30 152 22 lose-color))
      nil)
    (when (state :paused)
      (fbl.draw/rectangle! [16 140 260 46] panel-color)
      (fbl.draw/rectangle-wires! [16 140 260 46] panel-border)
      (ui/draw-text! "Paused — P to resume" 30 152 22 hud-color))
    (when-let [pointer (ui/pointer-units)]
      (fbl.draw/circle-wires! pointer 7 [0 0 0])
      (fbl.draw/circle-wires! pointer 6 [245 245 245]))))

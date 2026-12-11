(import entities/player :as player)
(import scenes/arena :as arena)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)

(def- hud-color [232 244 246])

(defn draw!
  "Draw the round score, controls, result, and reticle."
  [state]
  (let [health ((fbl.ent/data (state :player)) :health)]
    (fbl.draw/text! (string "Health  " health "/" player/max-health) 20 18 24 hud-color)
    (fbl.draw/text! (string "Score  " (state :score) "/" (length arena/spawns)) 20 49 24 hud-color)
    (fbl.draw/text! "WASD Move   Space Jump   Left click Punch   R Restart   B Debug   G Graphics"
                    20 88 17 hud-color)
    (case (state :result)
      :won (fbl.draw/text! "Arena cleared. Press R to play again." 20 122 24 [147 241 183])
      :lost (fbl.draw/text! "Robot down. Press R to play again." 20 122 24 [255 146 128])
      nil)
    (when-let [pointer (fbl.input/pointer-pos)]
      (fbl.draw/circle-wires! pointer 7 [0 0 0])
      (fbl.draw/circle-wires! pointer 6 [245 245 245]))))

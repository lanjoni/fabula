(import fbl/render :as fbl.render)

# Robot_No doubles as a flinch. The GLB has no damage clip.
(def- clips {:idle 2 :walk 10 :jump 3 :punch 5 :damage 4 :die 1})

(defn start!
  "Start the selected robot animation."
  [data clip]
  (fbl.render/anim-play! (data :mesh) (clips clip) (or (= clip :idle) (= clip :walk)))
  (put data :clip clip)
  (put data :clip-time 0))

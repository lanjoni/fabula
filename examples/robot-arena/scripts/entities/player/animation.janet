(import fbl/ent :as fbl.ent)

# Robot_Yes doubles as a flinch. The GLB has no damage clip.
# Robot_Running drives the fast walk state.
(def- clips {:idle 2 :walk 6 :jump 3 :punch 5 :damage 13 :die 1})
(def- fades {:idle 0.18 :walk 0.15 :jump 0.10 :punch 0.10 :damage 0.08 :die 0.20})
(def- speeds {:walk 1.25})

(defn start!
  "Start the selected robot animation with a crossfade from the active clip."
  [data clip]
  (fbl.ent/anim-play! (data :model)
                      (clips clip)
                      {:loop (or (= clip :idle) (= clip :walk))
                       :fade (fades clip)
                       :speed (get speeds clip 1)})
  (put data :clip clip)
  (put data :clip-time 0))

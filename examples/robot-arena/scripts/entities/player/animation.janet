(import fbl/render :as fbl.render)

# Robot_No doubles as a flinch. The GLB has no damage clip.
(def- clips {:idle {:index 2 :last 200 :loop true}
            :walk {:index 10 :last 57 :loop true}
            :jump {:index 3 :last 42}
            :punch {:index 5 :last 50}
            :damage {:index 4 :last 19}
            :die {:index 1 :last 57}})

(defn start!
  "Start the selected robot animation."
  [data clip]
  (put data :clip clip)
  (put data :clip-time 0))

(defn update!
  "Advance the clip timer and pose the robot."
  [mesh data dt]
  (update data :clip-time + dt)
  (let [clip (clips (data :clip))
        frame (* 60 (data :clip-time))
        last-frame (clip :last)]
    (fbl.render/anim-frame! mesh (clip :index)
                            (if (clip :loop) (mod frame last-frame) (min frame last-frame)))))

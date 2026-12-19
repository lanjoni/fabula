(import fbl/audio :as fbl.audio)
(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/scene :as fbl.scene)

(def asset-dir "examples/audio-demo/assets/")
(def emitter-radius 5)
(def emitter-height 1)
(def music-volume 0.32)
(def volume-step 0.1)

(var ping nil)
(var music nil)
(var audio-ok false)
(var music-on false)
(var master 1)
(var emitter-angle 0)
(var pulse -1)

(fbl.input/configure!
  {:key->action {fbl.keys/space :center-ping
                 fbl.keys/e :emit-ping
                 fbl.keys/m :music-toggle
                 fbl.keys/minus :volume-down
                 fbl.keys/equal :volume-up}})

(defn emitter-pos [angle]
  [(* emitter-radius (math/cos angle))
   emitter-height
   (* emitter-radius (math/sin angle))])

(defn clamp [value low high]
  (min high (max low value)))

(defn create! []
  (set emitter-angle 0)
  (set pulse -1)
  (set audio-ok (fbl.audio/ready?))
  (when audio-ok
    (set ping (fbl.audio/load-sound! (string asset-dir "ping.wav")))
    (set music (fbl.audio/load-music! (string asset-dir "loop.wav")))
    (fbl.audio/set-music! music {:volume music-volume :loop true})
    (fbl.audio/play-music! music)
    (set music-on true))
  (fbl.camera/set-mode! :orbit {:center [0 1 0] :distance 15 :pitch 0.45 :yaw 0.7}))

(defn toggle-music! []
  (when audio-ok
    (if music-on
      (do
        (fbl.audio/stop-music! music)
        (set music-on false))
      (do
        (fbl.audio/play-music! music)
        (set music-on true)))))

(defn update-master! [delta]
  (when audio-ok
    (set master (clamp (+ master delta) 0 1))
    (fbl.audio/set-master-volume! master)))

(defn draw-hud! [pos]
  (let [music-label (if (and audio-ok music-on) "playing" (if audio-ok "stopped" "unavailable"))
        ready-label (if audio-ok "audio ready" "audio unavailable (no device)")]
    (fbl.draw/text! "fabula audio-demo" 16 14 24 [235 241 245])
    (fbl.draw/text! "Space center ping   E positional ping   M music   -/= master volume"
                    16 46 17 [180 205 220])
    (fbl.draw/text! "emitter orbits at radius 5; E pings it at its position"
                    16 74 17 [255 196 120])
    (fbl.draw/text! (string "music " music-label "   master " master "   " ready-label)
                    16 98 17 [150 220 190])))

(defn update! [frame]
  (let [dt (frame :delta)
        angle (+ emitter-angle (* 0.7 dt))
        pos (emitter-pos angle)]
    (set emitter-angle angle)
    (when (< pulse 1.2)
      (set pulse (+ pulse dt)))
    (when (and audio-ok (fbl.input/just-pressed? :center-ping))
      (fbl.audio/play-sound! ping {:pos false :pan 0 :volume 1 :pitch 1}))
    (when (and audio-ok (fbl.input/just-pressed? :emit-ping))
      (fbl.audio/play-sound! ping {:pos pos :range 18 :volume 1 :pitch 1.25})
      (set pulse 0))
    (when (fbl.input/just-pressed? :music-toggle) (toggle-music!))
    (when (fbl.input/just-pressed? :volume-down) (update-master! (- volume-step)))
    (when (fbl.input/just-pressed? :volume-up) (update-master! volume-step))
    (fbl.draw/grid! 12 1)
    (fbl.draw/plane! [0 0 0] [7 7] [26 42 58])
    (fbl.draw/sphere! pos 0.45 [255 176 90])
    (fbl.draw/sphere-wires! pos 0.7 [255 226 180])
    (when (< pulse 1.2)
      (fbl.draw/sphere-wires! pos (+ 0.7 (* pulse 1.6)) [130 220 255]))
    (draw-hud! pos)))

(defn destroy! []
  (when audio-ok
    (when music (fbl.audio/stop-music! music))
    (when music (fbl.audio/unload! music))
    (when ping (fbl.audio/unload! ping)))
  (set ping nil)
  (set music nil)
  (set audio-ok false)
  (set music-on false))

(fbl.scene/register! {:demo {:create create! :update update! :destroy destroy!}}
                    {:start-only [:demo]})

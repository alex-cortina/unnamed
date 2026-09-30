# Prison combat music

- Source: the user's `Downloads/Ruño de Boscura.wav` (Suno export).
- Preserved master: `art/audio/prison-combat-master.wav`.
- Game copy: `game/assets/audio/prison_combat.ogg`, encoded with FFmpeg libvorbis quality 6.
- Combat music starts with room 1's first zombie and plays in all seven rooms. It starts at silence and fades to -4 dB over the two-second stand-up spawn (6 dB louder than the original level, approximately double the playback amplitude). The track repeats while enemies remain and stops immediately on the last death. Death of the player stops it too.
- Seven waves: 1, 3, 6, 12, 16, 20, 30. Room 1 keeps the cell and crystal; rooms 2–7 reuse the gate hall. The final cleared room's top gate returns to the title screen.
- Between rooms, the combat track resumes from its last cutoff position with the same spawn fade-in. Time spent in a cleared room does not advance the track. A new run resets the position to the beginning.

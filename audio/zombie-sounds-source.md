# Zombie sounds

The user's picks from Pixabay (2026-10-10), downloaded by the user and moved here from Downloads.

- `audio/zombie-attack.mp3`: "Zombie Attack" (freesound_community, Pixabay 6419). Its last four snarls are cut into
  `game/assets/audio/zombie/attack_1.ogg` .. `attack_4.ogg` (3.36-5.34 s, 5.34-6.23 s, 6.26-6.86 s, 6.92-7.76 s), each
  levelled to about -24 dB mean (within 1.4 dB of each other), a 0.02 s fade in and a 0.12 s fade out. The first four
  are quiet breaths, unused.
- `audio/zombie-pain.mp3`: "Zombie Pain 1" (freesound_community, Pixabay 95166). Game copy `zombie/hit.ogg`: its
  first 0.09 s of silence cut, a 0.2 s fade out.
- `audio/wet-splat-impact.mp3`: "Wet Splat Impact" (Universfield, Pixabay 567197). Game copy `zombie/death.ogg`: the
  first 0.85 s, a 0.15 s fade out.

All encoded with FFmpeg libvorbis quality 6. Zombie plays them (ATTACK_SOUNDS, HIT_SOUND, DEATH_SOUND).

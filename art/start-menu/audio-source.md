# Start-menu music

- Source supplied by the user: `C:/dev/unnamed/main-menu-spell-sworn.m4a` (SPELLSWORN main-menu music).
- In-game asset: `game/assets/audio/spellsworn_main_menu.ogg`, replacing the previous Forest Prison menu track.
- Source audio: stereo Opus, 48 kHz, 212.600 seconds.
- Conversion: FFmpeg, Ogg Vorbis quality 5; stereo and 48 kHz preserved. No normalization, trimming, or fades baked into the file.
- Converted duration: 212.6135 seconds (codec padding difference of 13.5 ms); 3,956,457 bytes.
- Verification: the complete converted track decodes without errors. The source SHA-256 before and after conversion is `CE7FB532092F54D8187C4111D090F6FD1BBB819ECED6595CA9B39E3C943292A2`.
- The source file remains untouched. Looping, playback volume, and the fade into gameplay are controlled by the menu in Godot.

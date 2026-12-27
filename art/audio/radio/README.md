# Engineering channel

Twenty-seven original English lines written for the three Lunar Frontier specialists and performed with Sound's synthetic catalogue voices. The editable masters here are the approved mono 48 kHz FLAC takes. They preserve the natural pauses and the spoken launch count. Dialogue text, speaker attribution and the one-shot sequence are in [the watch channel](../../../scripts/audio/watch_channel.gd).

Inez has a dry, amused response to her first autonomous dispatch. Sam speaks plainly and finds a use for the parts tray. Noor takes the team through ignition and docking. Later takes cover a jammed screen, low furnace voltage, a frozen inlet, first power from the ridge, polar survey equipment, the third crew member, spare oxygen and the conversation after departure. Multiple readings were auditioned, including three paired versions of the same conversation. Edits shorten gaps inside sentences, remove false starts and retain a brief breath on each side. Radio and chamber ambience are separate. Voices remain understandable with the effects fader off.

Run `python3 art/audio/radio/prepare.py` from the repository root. Requires Python 3 and FFmpeg with libvorbis. The script filters the headset band, applies light compression and measures each stem before applying its static trim and limiting peaks. It preserves the length of the countdown. The two last quiet remarks target a lower level than the operational calls. All cues use the dedicated Radio bus in Godot.

The full audio preparation command `bash art/audio/prepare.sh` also runs this step. Import the project again if a runtime file changed. Run `tools/check.sh crew/channel` to check routing, clips, caption timing and interrupted conversations.

The Frontier crew enters through the dry side of the lock. The batch derives `inez_aboard.ogg` from the first 2.16 seconds of `inez_ramp.flac`, with the last 100 ms fading inside the pause. This gives 28 playback cues from 27 original stems. The longer call remains available for the ramp arrival in the original campaign.

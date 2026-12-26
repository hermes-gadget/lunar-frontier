# Flight identity

Meridian is an original display face. Transit is its compact instrument companion. Both use a common set of expanded centrelines with hand-shaped shoulders and straight-cut joins. The double strut mission badge repeats the insignia on Shearwater. Body copy uses Godot’s built-in interface font for small sizes, mixed case and symbols.

Run `python3 art/identity/meridian.py` from the project root with fontTools 4.69.1 and Shapely 2.2.0. Both TTF outputs are deterministic. The application badge is editable vector art in `assets/identity/patch.svg`.

Capture the original title backdrop after importing the project. Run `LF_SIZE=2560x1440 tools/study.sh "$PWD/captures/identity" 3 title` on a Linux workstation with Xvfb and a Vulkan driver. Review the resulting in-engine PNG before replacing `assets/identity/title.png`. Text and gradients remain independent UI elements.

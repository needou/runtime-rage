"""Remove the painted loading bar from the splash art and export a boot PNG."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SRC = Path(
	r"C:\Users\hongqi\.cursor\projects\d-game-project\assets"
	r"\c__Users_hongqi_AppData_Roaming_Cursor_User_workspaceStorage_9722195eddd62e734e00433927e33494_images_90_________-7cabeea2-7f8f-419f-9b37-881063e86626.jpg"
)
OUT = Path(__file__).resolve().parents[1] / "textures" / "splash_boot.png"


def main() -> None:
	im = Image.open(SRC).convert("RGB")
	# Painted LOADING text + bar on the 1024x576 source.
	x0, y0, x1, y1 = 308, 428, 722, 550
	rw, rh = x1 - x0, y1 - y0
	# Clone cobblestone from the left side of the same rows.
	patch = im.crop((28, y0, 298, y1)).resize((rw, rh), Image.Resampling.BICUBIC)

	mask = Image.new("L", (rw, rh), 0)
	draw = ImageDraw.Draw(mask)
	draw.rounded_rectangle((4, 4, rw - 5, rh - 5), radius=14, fill=255)
	mask = mask.filter(ImageFilter.GaussianBlur(radius=7))

	im.paste(patch, (x0, y0), mask)
	out = im.resize((1280, 720), Image.Resampling.LANCZOS)
	OUT.parent.mkdir(parents=True, exist_ok=True)
	out.save(OUT, "PNG")
	print("wrote", OUT, out.size)


if __name__ == "__main__":
	main()

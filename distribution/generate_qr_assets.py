"""Generate permanent ShilpHub Android download QR assets (PNG, SVG, PDF poster)."""

import hashlib
import os
import qrcode
import qrcode.image.svg
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.lib.utils import ImageReader
from reportlab.pdfgen import canvas

URL = "https://shilphub.pages.dev/download"
OUT_DIR = r"M:\Projects\shilphub\distribution"
WEB_DL_DIR = r"M:\Projects\shilphub\web\download"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(WEB_DL_DIR, exist_ok=True)

# 1. Generate high-contrast PNG QR code (error correction H, quiet zone 4 modules)
qr_png = qrcode.QRCode(
    version=None,
    error_correction=qrcode.constants.ERROR_CORRECT_H,
    box_size=32,
    border=4,
)
qr_png.add_data(URL)
qr_png.make(fit=True)
encoded_data = b"".join(dc.data for dc in qr_png.data_list).decode("utf-8")
assert encoded_data == URL, f"URL mismatch: {encoded_data!r} != {URL!r}"

img = qr_png.make_image(fill_color="#0F172A", back_color="#FFFFFF").convert("RGB")
png_path = os.path.join(OUT_DIR, "ShilpHub_Download_QR.png")
img.save(png_path, format="PNG", optimize=True)

web_png_path = os.path.join(WEB_DL_DIR, "ShilpHub_Download_QR.png")
img.resize((600, 600)).save(web_png_path, format="PNG", optimize=True)

# 2. Generate crisp vector SVG QR code
qr_svg = qrcode.QRCode(
    version=None,
    error_correction=qrcode.constants.ERROR_CORRECT_H,
    box_size=10,
    border=4,
)
qr_svg.add_data(URL)
qr_svg.make(fit=True)
svg_img = qr_svg.make_image(image_factory=qrcode.image.svg.SvgPathImage)
svg_path = os.path.join(OUT_DIR, "ShilpHub_Download_QR.svg")
svg_img.save(svg_path)

web_svg_path = os.path.join(WEB_DL_DIR, "ShilpHub_Download_QR.svg")
svg_img.save(web_svg_path)

# 3. Generate printable A4 PDF poster
pdf_path = os.path.join(OUT_DIR, "ShilpHub_Download_Poster.pdf")
w, h = A4
navy = colors.HexColor("#0F172A")
navy_light = colors.HexColor("#1E293B")
yellow = colors.HexColor("#FACC15")
slate = colors.HexColor("#64748B")
bg = colors.HexColor("#F8FAFC")
border = colors.HexColor("#E2E8F0")

c = canvas.Canvas(pdf_path, pagesize=A4)
c.setTitle("ShilpHub Android App Download Poster")
c.setAuthor("ShilpHub")
c.setSubject(f"Scan to download ShilpHub Android App: {URL}")

# Page background
c.setFillColor(bg)
c.rect(0, 0, w, h, stroke=0, fill=1)

# Top Navy Header Band
header_h = 68 * mm
c.setFillColor(navy)
c.rect(0, h - header_h, w, header_h, stroke=0, fill=1)
# Construction Yellow accent bar
c.setFillColor(yellow)
c.rect(0, h - header_h - 3 * mm, w, 3 * mm, stroke=0, fill=1)

# Brand mark
c.setFillColor(yellow)
c.roundRect(w / 2 - 42 * mm, h - 30 * mm, 12 * mm, 12 * mm, 2.5 * mm, stroke=0, fill=1)
c.setFillColor(navy)
c.setFont("Helvetica-Bold", 18)
c.drawCentredString(w / 2 - 36 * mm, h - 26.2 * mm, "S")

c.setFillColor(colors.white)
c.setFont("Helvetica-Bold", 34)
c.drawString(w / 2 - 26 * mm, h - 28 * mm, "ShilpHub")

c.setFillColor(yellow)
c.setFont("Helvetica-Bold", 13)
c.drawCentredString(w / 2, h - 41 * mm, "Connecting Construction. Building Together.")

c.setFillColor(colors.HexColor("#CBD5E1"))
c.setFont("Helvetica", 11)
c.drawCentredString(w / 2, h - 52 * mm, "Official Construction Marketplace  -  Android Mobile App")

# White Card containing QR Code
card_w = 132 * mm
card_h = 138 * mm
card_x = (w - card_w) / 2
card_y = h - header_h - 15 * mm - card_h

c.setFillColor(colors.white)
c.setStrokeColor(border)
c.setLineWidth(1.2)
c.roundRect(card_x, card_y, card_w, card_h, 5 * mm, stroke=1, fill=1)

c.setFillColor(navy)
c.setFont("Helvetica-Bold", 15)
c.drawCentredString(w / 2, card_y + card_h - 14 * mm, "Scan to Download the Android App")

qr_size = 94 * mm
qr_x = (w - qr_size) / 2
qr_y = card_y + 24 * mm
c.drawImage(ImageReader(png_path), qr_x, qr_y, width=qr_size, height=qr_size, mask="auto")

c.setFillColor(navy_light)
c.setFont("Helvetica-Bold", 11)
c.drawCentredString(w / 2, card_y + 12 * mm, URL)

# 3-Step Install Instructions
steps_y = card_y - 16 * mm
c.setFillColor(navy)
c.setFont("Helvetica-Bold", 13)
c.drawCentredString(w / 2, steps_y, "How to Install on Android")

steps = [
    ("1", "Scan the QR code with your Android camera or open the link above."),
    ("2", "Tap 'Download Android App' to get the official signed ShilpHub APK."),
    ("3", "Open the downloaded APK and allow installation from your browser if prompted."),
]
sy = steps_y - 11 * mm
for num, txt in steps:
    c.setFillColor(yellow)
    c.circle(32 * mm, sy + 1.5 * mm, 4 * mm, stroke=0, fill=1)
    c.setFillColor(navy)
    c.setFont("Helvetica-Bold", 10)
    c.drawCentredString(32 * mm, sy + 0.2 * mm, num)
    c.setFont("Helvetica", 11)
    c.drawString(40 * mm, sy + 0.2 * mm, txt)
    sy -= 10 * mm

# Metadata strip
meta_y = 22 * mm
c.setFillColor(colors.white)
c.setStrokeColor(border)
c.roundRect(22 * mm, meta_y, w - 44 * mm, 16 * mm, 3 * mm, stroke=1, fill=1)
c.setFillColor(slate)
c.setFont("Helvetica", 9.5)
c.drawCentredString(
    w / 2,
    meta_y + 6.5 * mm,
    "Version 1.0.0+1  |  Requires Android 7.0 (API 24)+  |  Permanent QR Code (updates via download page)",
)

# Footer
c.setFillColor(slate)
c.setFont("Helvetica", 8.5)
c.drawCentredString(
    w / 2,
    11 * mm,
    "2026 ShilpHub  -  Workers | Jobs | Materials | Suppliers | Equipment | Rentals | Orders | Chat",
)

c.showPage()
c.save()

print(f"ENCODED_URL={encoded_data}")
print(f"QR_VERSION={qr_png.version}")
print(f"QR_ERROR_CORRECTION=H (30% recovery)")
print(f"QR_QUIET_ZONE_MODULES=4")
print(f"QR_PNG_SIZE_PX={img.size[0]}x{img.size[1]}")
for p in (png_path, svg_path, pdf_path, web_png_path, web_svg_path):
    with open(p, "rb") as f:
        digest = hashlib.sha256(f.read()).hexdigest().upper()
    print(f"FILE={p} | BYTES={os.path.getsize(p)} | SHA256={digest}")

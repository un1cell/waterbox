#!/usr/bin/env python3
"""Renders scripts/icon.svg to the app icon (opaque, square; iOS applies the
mask). Needs Playwright and Pillow."""
import io
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parent.parent
with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={"width": 1024, "height": 1024})
    page.set_content("<body style='margin:0'>" + (root / "scripts/icon.svg").read_text())
    png = page.screenshot()
    browser.close()
Image.open(io.BytesIO(png)).convert("RGB").save(
    root / "App/Assets.xcassets/AppIcon.appiconset/icon-1024.png")

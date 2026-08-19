import os
from PIL import Image, ImageChops

def process_logo(input_path, output_path):
    if not os.path.exists(input_path):
        alt = input_path.replace('.png', '.jpg')
        if os.path.exists(alt):
            input_path = alt
            
    print(f"Processing {input_path}...")
    img = Image.open(input_path).convert("RGBA")
    
    # Calculate difference from white background
    bg = Image.new("RGBA", img.size, (255, 255, 255, 255))
    diff = ImageChops.difference(img, bg)
    
    # Convert to grayscale to use as a mask
    gray = diff.convert("L")
    # Threshold to ignore near-white pixels (difference < 15 is ignored)
    mask = gray.point(lambda p: 255 if p > 15 else 0)
    
    bbox = mask.getbbox()
    if bbox:
        img = img.crop(bbox)
        print(f"Cropped to bounding box: {bbox}")
    else:
        print("No bounding box found, image might be entirely white.")
    
    # Calculate 15% padding
    max_dim = max(img.size)
    # Add 15% of max_dim to each side, meaning total size is 1.3 * max_dim
    new_dim = int(max_dim * 1.3)
    
    # Create new transparent image
    padded = Image.new("RGBA", (new_dim, new_dim), (255, 255, 255, 0))
    
    # Paste centered
    x = (new_dim - img.width) // 2
    y = (new_dim - img.height) // 2
    padded.paste(img, (x, y))
    
    padded.save(output_path, "PNG")
    print(f"Saved padded logo to {output_path}")

if __name__ == "__main__":
    process_logo("assets/logo.png", "assets/logo.png")

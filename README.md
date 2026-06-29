# NDBI Analysis — Delhi, India
## Urban Built-up Index from Sentinel-2 using GDAL

### Study Area
Delhi, India — one of the fastest growing urban areas in the world.

### Data
- Sentinel-2 L2A (May 2026)
- Tiles: T43RFM + T43RGM
- Source: Copernicus Data Space

### Methodology
1. Build VRT mosaic from two adjacent Sentinel-2 tiles
2. Clip to Delhi boundary (EPSG:4326 → handled automatically by gdalwarp)
3. Resample Band 11 from 20m to 10m matching Band 8 exact extent using -te
4. Calculate NDBI = (SWIR - NIR) / (SWIR + NIR)
5. Build overviews for fast rendering
6. Export as Cloud Optimized GeoTIFF (COG)

### Results
![NDBI Map](NDBI Delhi 2026.png)

### Limitations
NDBI shows a known false-positive over water bodies (Yamuna river
visible with mild positive values) because both NIR and SWIR are
strongly absorbed by water, sometimes producing small positive ratios
similar to built-up signatures. Addressable by masking with NDWI or
the Sentinel-2 Scene Classification Layer (SCL).

### How to Run
git clone https://github.com/yourusername/delhi-ndbi
chmod +x ndbi_delhi.sh
./ndbi_delhi.sh

### Requirements
- GDAL >= 3.0
- Sentinel-2 L2A bands B08 (10m) and B11 (20m) from Copernicus
- Delhi boundary GeoJSON (included as New_Delhi.geojson)

#!/bin/bash
# ══════════════════════════════════════════════════════════
# NDBI Calculation Pipeline — Delhi, India
# Data: Sentinel-2 L2A (Tiles T43RFM + T43RGM)
# Date: May 2026
# Author: Md Kashif
# ══════════════════════════════════════════════════════════

# ── Configuration — edit these paths ──────────────────────
TILE1="$HOME/Downloads/S2A_MSIL2A_20260515T053241_N0512_R105_T43RFM_20260515T102157.SAFE"
TILE2="$HOME/Downloads/S2A_MSIL2A_20260515T053241_N0512_R105_T43RGM_20260515T102157.SAFE"
AOI="$HOME/Downloads/ndbi/New_Delhi.geojson"
OUTDIR="$HOME/Downloads/ndbi"

# ── Step 1: Create filelists ───────────────────────────────
echo "Step 1: Creating filelists..."

find $TILE1 -name "*B08_10m.jp2" > $OUTDIR/B08_filelist.txt
find $TILE2 -name "*B08_10m.jp2" >> $OUTDIR/B08_filelist.txt

find $TILE1 -name "*B11_20m.jp2" > $OUTDIR/B11_filelist.txt
find $TILE2 -name "*B11_20m.jp2" >> $OUTDIR/B11_filelist.txt

echo "B08 filelist contents:"
cat $OUTDIR/B08_filelist.txt
echo "B11 filelist contents:"
cat $OUTDIR/B11_filelist.txt

# ── Step 2: Build VRT mosaics ──────────────────────────────
echo "Step 2: Building VRT mosaics..."

gdalbuildvrt $OUTDIR/B08_mosaic.vrt -input_file_list $OUTDIR/B08_filelist.txt
gdalbuildvrt $OUTDIR/B11_mosaic.vrt -input_file_list $OUTDIR/B11_filelist.txt

# ── Step 3: Clip to Delhi boundary ─────────────────────────
# Note: gdalwarp handles CRS mismatch between shapefile (EPSG:4326)
# and raster (EPSG:32643) automatically — no reprojection needed!
echo "Step 3: Clipping to Delhi AOI..."

gdalwarp \
  -cutline $AOI \
  -crop_to_cutline \
  -co COMPRESS=DEFLATE \
  -co TILED=YES \
  $OUTDIR/B08_mosaic.vrt \
  $OUTDIR/B08_Delhi.tif

gdalwarp \
  -cutline $AOI \
  -crop_to_cutline \
  -co COMPRESS=DEFLATE \
  -co TILED=YES \
  $OUTDIR/B11_mosaic.vrt \
  $OUTDIR/B11_Delhi.tif

# ── Step 4: Resample B11 from 20m to 10m ───────────────────
# Uses -te to force exact extent matching B08 — avoids 1 pixel
# dimension mismatch that would break gdal_calc.py
echo "Step 4: Resampling B11 to 10m..."

gdalwarp \
  -tr 10 10 \
  -r bilinear \
  -te 679860.000 3143960.000 729730.000 3196860.000 \
  -co COMPRESS=DEFLATE \
  -co TILED=YES \
  $OUTDIR/B11_Delhi.tif \
  $OUTDIR/B11_Delhi_resampled.tif

# ── Step 5: Calculate NDBI ─────────────────────────────────
# Formula: NDBI = (SWIR - NIR) / (SWIR + NIR)  [SWIR=B11, NIR=B8]
#
# .astype(float): bands are uint16 (unsigned, 0-65535). B-A can be
# negative, which underflows/wraps on unsigned ints (e.g. -265
# becomes 65271). Casting to float fixes this before subtraction.
#
# numpy.where(condition, if_true, if_false) = inline pixel-wise
# IF-ELSE, used here to mask nodata pixels (where both bands = 0,
# i.e. outside the clipped AOI). If (A+B)!=0, compute NDBI normally; 
# else write -999 directly, avoiding 0/0 (NaN) and the divide-by-zero 
# warning.
#
# Note: -999 inside --calc WRITES the value into nodata pixels;
# --NoDataValue=-999 LABELS it in metadata so GIS tools ignore it.
# Both needed together.
echo "Step 5: Calculating NDBI..."

gdal_calc.py \
  -A $OUTDIR/B08_Delhi.tif \
  -B $OUTDIR/B11_Delhi_resampled.tif \
  --outfile $OUTDIR/ndbi_Delhi.tif \
  --calc="numpy.where((A+B)!=0, (B.astype(float)-A.astype(float))/(B.astype(float)+A.astype(float)), -999)" \
  --type Float32 \
  --NoDataValue=-999

# ── Step 6: Build overviews ────────────────────────────────
# Embeds pyramid levels inside the TIF for fast rendering
# Adds ~1/3 of file size — expected behaviour
# 'average' is correct resampling for continuous NDBI values
echo "Step 6: Building overviews..."

gdaladdo -r average $OUTDIR/ndbi_Delhi.tif

# ── Step 7: Export as Cloud Optimized GeoTIFF ──────────────
# COG is the modern standard for web-hosted rasters
# TILED=YES not needed — COG is tiled by definition
echo "Step 7: Exporting as Cloud Optimized GeoTIFF..."

gdal_translate \
  -of COG \
  -co COMPRESS=DEFLATE \
  $OUTDIR/ndbi_Delhi.tif \
  $OUTDIR/ndbi_Delhi_cog.tif

echo "══════════════════════════════════════════════════════"
echo "Done! Final output: $OUTDIR/ndbi_Delhi_cog.tif"
echo "══════════════════════════════════════════════════════"
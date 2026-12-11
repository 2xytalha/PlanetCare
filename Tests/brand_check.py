import json, struct, xml.etree.ElementTree as ET, zlib
from pathlib import Path
root = Path("PlantCare/Assets.xcassets/AppIcon.appiconset")
for spec in json.loads((root/"Contents.json").read_text())["images"]:
    b = (root/spec["filename"]).read_bytes()
    assert b[:8] == b"\x89PNG\r\n\x1a\n"
    assert struct.unpack(">II",b[16:24]) == (1024,1024)
    i=8; colors=None; raw=b""
    while i<len(b):
        n=struct.unpack(">I",b[i:i+4])[0]
        tag=b[i+4:i+8]; payload=b[i+8:i+8+n]
        assert zlib.crc32(tag+payload) == struct.unpack(">I",b[i+8+n:i+12+n])[0]
        if tag==b"PLTE": colors=[tuple(payload[j:j+3]) for j in range(0,len(payload),3)]
        if tag==b"IDAT": raw+=payload
        i+=n+12
    assert colors and len(colors)==2
    def lum(rgb):
        f=lambda x: x/255/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4
        return sum(v*f(c) for v,c in zip((.2126,.7152,.0722),rgb))
    l=sorted(map(lum,colors))
    assert (l[1]+.05)/(l[0]+.05)>=3
    rows=zlib.decompress(raw)
    assert len(rows)==1024*129
    pix=[[bool(rows[(y*64+32)*129+1+(x*64+32)//8] & (128>>((x*64+32)%8))) for x in range(16)] for y in range(16)]
    assert 20 < sum(map(sum,pix)) < 160
    print(spec["filename"],"contrast",round((l[1]+.05)/(l[0]+.05),2))
    print("\n".join("".join("##" if v else "  " for v in row) for row in pix))
svg=ET.parse("docs/brand/nurture-heart.svg").getroot()
assert len(list(svg))==1 and list(svg)[0].attrib["fill-rule"]=="evenodd"
print("Brand structural checks passed; visual and competitor checks remain manual.")

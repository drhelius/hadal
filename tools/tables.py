import math
def tab(name, vals):
    out=[f"{name}:"]
    for i in range(0,len(vals),16):
        out.append("    .byte "+",".join(f"${v&255:02X}" for v in vals[i:i+16]))
    return "\n".join(out)
ray=[round(4*k*math.cos(a*math.pi/64)) for k in range(1,14) for a in range(128)]
rec=[65535]+[min(65535,round(65536/d)) for d in range(1,128)]
print("raytab = *-128")
print(tab("raytab1",ray))
print(tab("reciplo",[v&255 for v in rec]))
print(tab("reciphi",[v>>8 for v in rec]))

rows=[]
for y in range(16):
    bits="".join("1" if (d:=math.hypot(x-15.5,y+.5))<9 or d<12.5 and (x&1 or y&1) or d<16 and (x+y)&1 else "0" for x in range(32))
    rows+=[6]+list(int(bits,2).to_bytes(4,"big"))+[0]
print(tab("pix_disc",rows+[0]))
rows=[]
for r in ("0110110","1221221","1222221","0122210","0012100","0001000"):
    bits="".join(format({"0":0,"1":6,"2":p}[c],"03b") for p in range(1,6) for c in r+"0")
    rows+=[2+(len(bits)+7)//8]+list(int(bits.ljust((len(bits)+7)//8*8,"0"),2).to_bytes((len(bits)+7)//8,"big"))+[0]
print(tab("pix_pips",rows+[0]))
print(tab("atantab",[round(math.atan(i/32)*64/math.pi) for i in range(33)]))
from sprites import pack_row
body=["0011332200000000","0001133220000000","0000113322000000","0000113322330000","0000113323330000","0000113322300000","0001133220000000","0011332200000000",
      "0011332200000000","0011332200000000","3311332200000000","3331332200000000","0331133220000000","0001133220000000","0001133220000000","0011332200000000"]
tip =["0001332000000000","0001332000000000","0001332000000000","0011320000000000","0011320033000000","0001320330000000","0001323300000000","0001322000000000",
      "0301320000000000","0331320000000000","0031320000000000","0001320000000000","0001200000000000","0001200000000000","0000200000000000","0000200000000000"]
rows=[pack_row([int(c) for c in r],2) for r in body+[x if i%5 else x.replace("22","32") for i,x in enumerate(body)]]
print(tab("pix_kelp",b"".join(rows[:16])))
print(tab("pix_kelp16",b"".join(rows[16:])+b"\0"))
print(tab("pix_kelptip",b"".join(pack_row([int(c) for c in r],2) for r in tip)+b"\0"))

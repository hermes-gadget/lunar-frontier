"""Crossfade the end of a Sound ambience onto its head, maintaining stereo and phase."""
import subprocess
import sys
import numpy as np

name, volume, start, stop = sys.argv[1:]
sr = 48000
pcm = subprocess.check_output(['ffmpeg','-v','error','-i',f'art/audio/{name}.flac','-f','f32le','-ac','2','-ar',str(sr),'-'])
source = np.frombuffer(pcm,dtype='<f4').reshape(-1,2)[round(float(start)*sr):round(float(stop)*sr)]
n = int(sr*.8)
assert len(source) > n*3
phase = np.linspace(0,np.pi/2,n,dtype=np.float32)[:,None]
joint = source[-n:]*np.cos(phase) + source[:n]*np.sin(phase)
result = np.concatenate([source[n:-n],joint]) * (10**(float(volume)/20))
assert .001 < np.max(np.abs(result)) < 1.
subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(sr),'-i','-','-map_metadata','-1',
                '-fflags','+bitexact','-flags:a','+bitexact','-c:a','libvorbis','-q:a','6',f'assets/audio/loops/{name}.ogg'],input=result.astype('<f4').tobytes(),check=True)
print(name,'duration',len(result)/sr,'peak',float(np.abs(result).max()))

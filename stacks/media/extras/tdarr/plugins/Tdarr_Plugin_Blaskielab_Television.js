'use strict';
// Blaskielab Television: conservative, standalone classic transcode plugin.
const details = () => ({
  id: 'Tdarr_Plugin_Blaskielab_Television', Stage: 'Pre-processing', Name: 'Blaskielab Television',
  Type: 'Video', Operation: 'Transcode', Description: 'Selective HEVC NVENC, language-safe audio, Bazarr subtitle cleanup',
  Version: '1.1', Tags: 'pre-processing,ffmpeg,nvenc', Inputs: []
});
const plugin = (file) => {
  const response = {processFile:false,preset:'',container:'.mkv',handBrakeMode:false,FFmpegMode:true,infoLog:''};
  const streams = file.ffProbeData && file.ffProbeData.streams;
  const skip = (why) => ({...response,infoLog:why});
  if (!Array.isArray(streams) || !streams.length || streams.some(s=>!Number.isInteger(s.index))) return skip('Missing stream metadata; preserve source.');
  const videos = streams.filter(s=>s.codec_type==='video' && !Number(s.disposition?.attached_pic));
  const audios = streams.filter(s=>s.codec_type==='audio');
  if (videos.length!==1 || !audios.length || streams.some(s=>!['video','audio','subtitle','attachment'].includes(s.codec_type))) return skip('Unusual stream layout; manual review.');
  const v=videos[0];
  // Only positively identified 8-bit BT.709 progressive H.264 SDR is eligible.
  // Unknown color/HDR metadata, existing efficient codecs and other video are copied.
  const side=JSON.stringify(v.side_data_list||[]).toLowerCase();
  const name=String(file._id||file.file||'').toLowerCase();
  const protectedVideo=/dolby.?vision|dovi|hdr10|smpte2084|arib-std-b67|mastering display|content light|dynamic hdr/.test(side+' '+name)
    || /(^|[ ._\-])(hdr|dv|hlg)([ ._\-]|$)/.test(name);
  const bitrate=Number(v.bit_rate || v.tags?.BPS || v.tags?.['BPS-eng']);
  const encode=!protectedVideo && v.codec_name==='h264' && v.pix_fmt==='yuv420p'
    && v.color_transfer==='bt709' && v.color_primaries==='bt709' && v.color_space==='bt709'
    && v.field_order==='progressive' && Number(v.height)<=2160 && Number(v.width)<=3840
    && Number.isFinite(bitrate) && bitrate>=2500000;
  // Do not remux protected or ambiguous HDR / Dolby Vision video at all.
  if (protectedVideo || !['bt709','smpte170m','bt470bg'].includes(v.color_transfer) || !['bt709','smpte170m','bt470bg'].includes(v.color_primaries)) return skip('HDR or ambiguous color metadata; leave untouched.');
  const lang=s=>String(s.tags?.language||'und').toLowerCase().replace(/^en(g)?$/,'eng').replace(/^ja(p|pn)?$/,'jpn');
  const title=s=>String(s.tags?.title||'').toLowerCase();
  // Remove only positively identified accessibility/commentary audio when a
  // normal soundtrack of the same known language survives.
  const unwantedAudio=s=>Boolean(Number(s.disposition?.visual_impaired) || Number(s.disposition?.descriptions) || Number(s.disposition?.comment))
    || /\b(?:audio[ ._-]*description|descriptive[ ._-]*audio|described[ ._-]*video|visually[ ._-]*impaired|commentary|ad|dvs)\b/i.test(title(s));
  const removedAudio=audios.filter(s=>unwantedAudio(s) && lang(s)!=='und'
    && audios.some(t=>!unwantedAudio(t) && lang(t)===lang(s)));
  const keptAudio=audios.filter(s=>!removedAudio.includes(s));
  const normalAudio=keptAudio.filter(s=>!unwantedAudio(s));
  if (!normalAudio.length) return skip('No clearly identified normal audio; preserve source.');
  const subtitles=streams.filter(s=>s.codec_type==='subtitle');
  // Protect forced, signs/songs, styled and ambiguous tracks. Recognized
  // SDH/CC tracks may be removed even when language is unknown.
  // Ordinary subtitle removal still requires operator-verified Bazarr replacements.
  const removable=subtitles.filter(s=>s.disposition && Object.prototype.hasOwnProperty.call(s.disposition,'forced')
    && !Number(s.disposition.forced) && !/forced|signs|songs|foreign|translation/.test(title(s))
    && ['subrip','hdmv_pgs_subtitle','dvd_subtitle','mov_text'].includes(s.codec_name)
    && (Number(s.disposition.hearing_impaired) || /\b(?:sdh|cc|closed[ ._-]*captions?|hearing[ ._-]*impaired|hard[ ._-]*of[ ._-]*hearing)\b/i.test(title(s)) || lang(s)!=='und'));
  // Never generate compatibility audio from accessibility or commentary streams.
  const chosen=normalAudio.find(s=>Number(s.disposition?.default)===1) || normalAudio[0];
  const targetLang=lang(chosen);
  const same=normalAudio.filter(s=>lang(s)===targetLang);
  const surround=same.find(s=>Number(s.channels)>=6 && !/commentary|description/.test(title(s)));
  const stereoSource=same.find(s=>Number(s.channels)>=2 && !/commentary|description/.test(title(s)));
  const extra=[];
  if (targetLang!=='und' && stereoSource && !same.some(s=>s.codec_name==='aac' && Number(s.channels)===2)) extra.push({source:stereoSource,codec:'aac',channels:2,rate:'192k'});
  if (targetLang!=='und' && surround && !same.some(s=>s.codec_name==='ac3' && Number(s.channels)===6)) extra.push({source:surround,codec:'ac3',channels:6,rate:'640k'});
  const remux=String(file.container||'').toLowerCase()!=='mkv';
  if (!encode && !remux && !removable.length && !removedAudio.length && !extra.length) return skip('Already compliant.');
  const args=['-map','0'];
  for(const s of [...removable,...removedAudio]) args.push('-map','-0:'+s.index);
  for(const e of extra) args.push('-map','0:'+e.source.index);
  args.push('-map_metadata','0','-map_chapters','0','-c','copy');
  if(encode){
    const ordinal=streams.filter(s=>s.codec_type==='video').findIndex(s=>s.index===v.index);
    args.push('-c:v:'+ordinal,'hevc_nvenc','-preset:v:'+ordinal,'p6','-rc:v:'+ordinal,'vbr','-cq:v:'+ordinal,'22','-b:v:'+ordinal,'0','-bf:v:'+ordinal,'0','-pix_fmt:v:'+ordinal,'yuv420p');
  }
  // If a removed track was default, make a normal retained track the default.
  if (removedAudio.some(s=>Number(s.disposition?.default)) && !normalAudio.some(s=>Number(s.disposition?.default))) {
    const n=keptAudio.indexOf(chosen);
    args.push('-disposition:a:'+n,'+default');
  }
  extra.forEach((e,i)=>{
    const n=keptAudio.length+i;
    args.push('-c:a:'+n,e.codec,'-ac:a:'+n,String(e.channels),'-b:a:'+n,e.rate,'-disposition:a:'+n,'0','-metadata:s:a:'+n,'language='+targetLang);
  });
  // mov_text cannot be copied into MKV. Convert retained tracks to SRT.
  const kept=subtitles.filter(s=>!removable.includes(s));
  kept.forEach((s,i)=>{if(s.codec_name==='mov_text') args.push('-c:s:'+i,'srt');});
  args.push('-max_muxing_queue_size','4096');
  return {...response,processFile:true,preset:'<io> '+args.join(' '),infoLog:'NVENC='+encode+'; removed subtitles='+removable.length+'; added audio='+extra.length+'; removed accessibility/commentary audio='+removedAudio.length+'; normal audio retained.'};
};
module.exports={details,plugin};

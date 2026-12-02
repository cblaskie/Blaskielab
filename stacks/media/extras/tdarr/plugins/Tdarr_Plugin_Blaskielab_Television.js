'use strict';
// Blaskielab Television: conservative, standalone classic transcode plugin.
const details = () => ({
  id: 'Tdarr_Plugin_Blaskielab_Television', Stage: 'Pre-processing', Name: 'Blaskielab Television',
  Type: 'Video', Operation: 'Transcode', Description: 'Selective HEVC NVENC, language-safe audio, Bazarr subtitle cleanup',
  Version: '1.0', Tags: 'pre-processing,ffmpeg,nvenc', Inputs: []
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
  const subtitles=streams.filter(s=>s.codec_type==='subtitle');
  // Keep forced, signs/songs, styled and ambiguous unlabeled subtitle streams.
  // Ordinary explicitly language-tagged SRT/PGS/DVD/MovText subtitles are removable
  // only after the operator has arranged Bazarr replacements (see README).
  const removable=subtitles.filter(s=>s.disposition && Object.prototype.hasOwnProperty.call(s.disposition,'forced') && !Number(s.disposition.forced)
    && !/forced|signs|songs|foreign|translation|sdh/.test(title(s))
    && lang(s)!=='und' && ['subrip','hdmv_pgs_subtitle','dvd_subtitle','mov_text'].includes(s.codec_name));
  // Preserve all source audio tracks. Add at most one compatible track per run,
  // for original/default language and English where known. Never upmix.
  const chosen=audios.find(s=>Number(s.disposition?.default)===1) || audios[0];
  const targetLang=lang(chosen);
  const same=audios.filter(s=>lang(s)===targetLang);
  const surround=same.find(s=>Number(s.channels)>=6 && !/commentary|description/.test(title(s)));
  const stereoSource=same.find(s=>Number(s.channels)>=2 && !/commentary|description/.test(title(s)));
  const extra=[];
  if (targetLang!=='und' && stereoSource && !same.some(s=>s.codec_name==='aac' && Number(s.channels)===2)) extra.push({source:stereoSource,codec:'aac',channels:2,rate:'192k'});
  if (targetLang!=='und' && surround && !same.some(s=>s.codec_name==='ac3' && Number(s.channels)===6)) extra.push({source:surround,codec:'ac3',channels:6,rate:'640k'});
  const remux=String(file.container||'').toLowerCase()!=='mkv';
  if (!encode && !remux && !removable.length && !extra.length) return skip('Already compliant.');
  const args=['-map','0'];
  for(const s of removable) args.push('-map','-0:'+s.index);
  for(const e of extra) args.push('-map','0:'+e.source.index);
  args.push('-map_metadata','0','-map_chapters','0','-c','copy');
  if(encode){
    const ordinal=streams.filter(s=>s.codec_type==='video').findIndex(s=>s.index===v.index);
    args.push('-c:v:'+ordinal,'hevc_nvenc','-preset:v:'+ordinal,'p6','-rc:v:'+ordinal,'vbr','-cq:v:'+ordinal,'22','-b:v:'+ordinal,'0','-bf:v:'+ordinal,'0','-pix_fmt:v:'+ordinal,'yuv420p');
  }
  extra.forEach((e,i)=>{
    const n=audios.length+i;
    args.push('-c:a:'+n,e.codec,'-ac:a:'+n,String(e.channels),'-b:a:'+n,e.rate,'-disposition:a:'+n,'0','-metadata:s:a:'+n,'language='+targetLang);
  });
  // mov_text cannot be copied into MKV. Convert retained tracks to SRT.
  const kept=subtitles.filter(s=>!removable.includes(s));
  kept.forEach((s,i)=>{if(s.codec_name==='mov_text') args.push('-c:s:'+i,'srt');});
  args.push('-max_muxing_queue_size','4096');
  return {...response,processFile:true,preset:'<io> '+args.join(' '),infoLog:'NVENC='+encode+'; removed ordinary subtitles='+removable.length+'; added audio='+extra.length+'; source audio retained.'};
};
module.exports={details,plugin};

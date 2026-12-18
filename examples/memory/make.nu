#!/usr/bin/env nu
# Runs the step programs, narrates with Gemini TTS on fal and renders build/memory-code.mp4.

const VOICE = "Puck"
const STYLE = "Warm, curious science narrator. Energetic and brisk, with short pauses."
const FPS = 30
const GAP = 0.45

def main [
  --silent # no narration, so nothing is billed
] {
  cd ($env.FILE_PWD | path join ../..)
  let dir = "build/memory/steps"
  mkdir $dir

  for step in (ls examples/memory/steps | get name) {
    let name = $step | path basename
    print $"running ($name)"
    ^odin run $step -o:speed $"-out:($dir)/($name)" | save -f $"($dir)/($name).txt"
  }

  ^mise run dist
  ^odin build examples/memory -o:speed -out:build/memory/render -collection:libs=build/dist
  if $silent {
    ^build/memory/render $dir build/memory-code.mp4
  } else {
    let phases = ^build/memory/render say | lines | parse "{seconds}\t{text}"
    let beats = narrate $phases
    $beats | get seconds | str join "\n" | save -f build/memory/lengths.txt
    join-voice $beats build/memory/voice.wav
    ^build/memory/render $dir build/memory/picture.mp4 build/memory/lengths.txt
    let ffmpeg_args = [
      -loglevel error
      -y
      -i build/memory/picture.mp4
      -i build/memory/voice.wav
      -c:v copy
      -c:a aac
      -b:a 192k
      -movflags +faststart
      build/memory-code.mp4
    ]
    ^ffmpeg ...$ffmpeg_args
  }
  print "build/memory-code.mp4"
}

# One clip per phase, kept by its text. A phase lasts at least as long as its clip.
def narrate [phases: table] {
  mkdir build/memory/voice
  let key = open --raw ../gamedev-art/.env
    | lines
    | parse "{name}={value}"
    | where name == FAL_AI_API_KEY
    | get value.0
    | str trim --char '"'

  $phases | par-each --keep-order --threads 4 {|phase|
    let hash = $"($VOICE)|($STYLE)|($phase.text)" | hash md5
    let wav = $"build/memory/voice/($hash).wav"
    if not ($wav | path exists) {
      let reply = http post --content-type application/json --max-time 3min --headers {Authorization: $"Key ($key)"} https://fal.run/google/gemini-3.8-flash-tts {
        prompt: $phase.text
        voice: $VOICE
        style_instructions: $STYLE
      }
      http get --raw $reply.audio.url | save -f $wav
    }
    let probe_args = [-v error -show_entries format=duration -of csv=p=0 $wav]
    let spoken = ^ffprobe ...$probe_args
      | str trim
      | into float
    # Whole frames, so the sound and the picture stay together.
    let longest = ([($phase.seconds | into float) ($spoken + $GAP)] | math max)
    let frames = ($longest * $FPS) | math ceil
    let seconds = $frames / $FPS
    {wav: $wav, spoken: $spoken, chars: ($phase.text | str length --chars), seconds: $seconds}
  }
}

def join-voice [beats: table, out: string] {
  let inputs = $beats
    | each {|beat| ["-i" $beat.wav] }
    | flatten
  let pads = $beats
    | enumerate
    | each {|beat| $"[($beat.index):a]aresample=48000,apad=whole_dur=($beat.item.seconds)[a($beat.index)]" }
  let labels = $beats
    | enumerate
    | each {|beat| $"[a($beat.index)]" }
    | str join
  let filter = $pads
    | append $"($labels)concat=n=($beats | length):v=0:a=1,loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000[out]"
    | str join ";"
  let ffmpeg_args = [
    -loglevel error
    -y
    ...$inputs
    -filter_complex $filter
    -map "[out]"
    $out
  ]
  ^ffmpeg ...$ffmpeg_args
}

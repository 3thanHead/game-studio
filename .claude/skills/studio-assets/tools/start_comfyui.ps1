# Start the local ComfyUI server (browser UI + API) at http://127.0.0.1:8188
# Override the install location with $env:COMFYUI_HOME.
$home_dir = if ($env:COMFYUI_HOME) { $env:COMFYUI_HOME } else { "$env:USERPROFILE\ComfyUI" }
Set-Location $home_dir
& "$home_dir\venv\Scripts\python.exe" main.py --listen 127.0.0.1 --port 8188 @args

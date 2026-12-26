from PyInstaller.utils.hooks import collect_data_files, collect_dynamic_libs

binaries = collect_dynamic_libs("sr_vulkan_plugin_heif")
datas = collect_data_files("sr_vulkan_plugin_heif", includes=["_libs/*", "licenses/*"])
hiddenimports = ["sr_vulkan_plugin_heif"]

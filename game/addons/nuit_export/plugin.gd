@tool
extends EditorPlugin
# Registers the exporter that copies res://assets into exported games (PC, Android, iOS).

const AssetsExport := preload("res://addons/nuit_export/assets_export.gd")

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = AssetsExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null

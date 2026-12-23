class_name ProcessNode
extends Node
## 通用逐帧回调节点：用于在运行时附加自定义每帧逻辑。

var callback: Callable = Callable()


func setup(cb: Callable) -> void:
	callback = cb


func _process(delta: float) -> void:
	if callback.is_valid():
		callback.call(delta)

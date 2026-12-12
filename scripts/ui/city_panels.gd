extends RefCounted

const W := preload("res://scripts/ui/widgets.gd")
const Layers := preload("res://scripts/presentation/land_layers.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const LandMarket := preload("res://scripts/simulation/land_market.gd")
const Market := preload("res://scripts/simulation/market.gd")
const PAGES := {"land":"土地","people":"人口","economy":"财政","layers":"图层"}

static func title(panel: BoxContainer, text: String, press: Callable) -> void:
	var row := HBoxContainer.new()
	panel.add_child(row)
	var heading := W.label(row,text,22,W.GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	W.button(row,"dismiss","",press,false,"close")

static func populate(panel: BoxContainer, page: String, editor: RefCounted, press: Callable, layer: String) -> void:
	var state: Dictionary = editor.game.state
	var map: RefCounted = editor.game.map
	if page == "inspect":
		var lot: Dictionary = map.find_lot(editor.selected)
		if lot.is_empty():
			return
		var b: Dictionary = map.occupant(lot.id)
		var name: String = "空地" if b.is_empty() else map.catalogue[b.kind].name
		title(panel,"%s  ·  宅地 %d" % [name,lot.id],press)
		W.label(panel,"第 %d 街区    地价 %.1f" % [lot.block + 1,lot.value])
		W.label(panel,"面积 %.0f    临街 %.1f" % [Geo.area(lot.poly),map.frontage(lot)])
		W.label(panel,"土地  %s    使用  %s" % [Layers.OWNERS.get(lot.owner,lot.owner), Layers.OWNERS.get(lot.rights,lot.rights)],16,W.PALE)
		if not b.is_empty():
			W.label(panel,"业主  %s    经营  %s" % [Layers.OWNERS.get(b.owner,b.owner),Layers.OWNERS.get(b.operator,b.operator)],16,W.PALE)
			W.label(panel,"居民 %d    雇员 %d" % [b.residents,b.employees])
			W.label(panel,"税款 %.2f    维护 %.2f" % [b.tax,b.maintenance])
			W.label(panel,"产销 %.1f    收入 %.2f" % [b.output,b.revenue])
			W.label(panel,"库存    谷 %.1f   粉 %.1f   饼 %.1f" % [b.inventory.grain,b.inventory.flour,b.inventory.bread],16,W.PALE)
		var offer := LandMarket.quote(map,state,lot)
		if not offer.is_empty():
			var deal: String = "收购土地" if offer.to == "commons" else "售予" + Layers.OWNERS[offer.to]
			W.button(panel,"transfer","%s   %.1f" % [deal,offer.price],press)
		else:
			W.label(panel,"当前无交易意愿",16,W.PALE)
		return
	title(panel,PAGES[page],press)
	match page:
		"land":
			W.label(panel,"道路 %d 段    街区 %d 个" % [map.roads.size(), map.blocks.size()])
			W.label(panel,"宅地 %d 块    建筑 %d 座" % [map.lots.size(), map.buildings.size()])
			for owner: String in Layers.OWNERS:
				var count: int = map.lots.filter(func(lot: Dictionary) -> bool: return lot.owner == owner).size()
				W.label(panel,"%s    %d 块" % [Layers.OWNERS[owner],count],17,Color(Layers.COLORS[owner]))
		"people":
			W.label(panel,"人口 %d    就业 %d / %d" % [state.population,state.jobs,state.labour])
			W.label(panel,"群体       人数       财富       组织度",16,W.PALE)
			for key: String in state.groups:
				var group: Dictionary = state.groups[key]
				W.label(panel,"%s      %d       %.1f      %d%%" % [Layers.OWNERS[key],group.count,group.wealth,group.organisation*100],17)
		"economy":
			W.label(panel,"市库 %.1f    债务 %.1f" % [state.treasury,state.debt])
			W.label(panel,"最近一日",16,W.PALE)
			W.label(panel,"税收 +%.2f    维护 −%.2f" % [state.taxes,state.upkeep])
			W.label(panel,"税率  %d%%" % roundi(state.tax_rate*100))
			var trade: Dictionary = state.market
			W.label(panel,"商品       产出      库存      单价",16,W.PALE)
			for good: String in Market.GOODS:
				W.label(panel,"%s       %3.0f       %3.0f       %.3f" % [Market.rules[good].name,trade.production[good],trade.stock[good],trade.prices[good]],17)
			W.label(panel,"进口谷物 %.0f    运费 %.2f" % [trade.imports,trade.freight],17)
			W.label(panel,"售出面包 %.0f    缺口 %.1f%%" % [trade.sold,state.unmet * 100.0],17)
		"layers":
			for key: String in Layers.LABELS:
				W.button(panel,"layer_"+key,Layers.LABELS[key],press,key==layer)
			if layer in ["group","owner"]:
				var row := HBoxContainer.new()
				panel.add_child(row)
				for key: String in Layers.OWNERS:
					W.label(row," "+Layers.OWNERS[key]+" ",16,Color(Layers.COLORS[key]))
			elif not layer.is_empty():
				W.label(panel,"深青  低值       暖黄  高值",16,W.PALE)
			W.button(panel,"layer_","原貌",press,layer.is_empty())

extends RefCounted
## Player options: persisted in user://settings.cfg. Also owns the input actions and UI language.

const ACTIONS := {
	"move_forward": [KEY_W, "Frente"], "move_back": [KEY_S, "Trás"],
	"move_left": [KEY_A, "Esquerda"], "move_right": [KEY_D, "Direita"],
	"run": [KEY_SHIFT, "Correr"], "jump": [KEY_SPACE, "Pular"], "punch": [KEY_F, "Soco"],
	"interact": [KEY_E, "Entrar/sair do carro"],
	"map": [KEY_M, "Abrir mapa"],
	"talk": [KEY_R, "Ação / conversar"],
	"horn": [KEY_H, "Buzina"],
	"block": [KEY_Q, "Defender"],
}
const CHOICES := {"quality": 3, "resolution": 3, "textures": 3, "distance": 3}
const DEFAULTS := {"quality": 2, "resolution": 2, "textures": 2, "distance": 1,
	"sfx": 0.8, "music": 0.5, "sensitivity": 1.0, "language": "pt",
	"character": "", "character_turned": false}
const ENGLISH := {
	"CONTINUAR": "CONTINUE", "INICIAR JOGO": "START GAME", "CARREGAR JOGO": "LOAD GAME",
	"NOVO JOGO": "NEW GAME", "OPÇÕES": "OPTIONS", "ESTATÍSTICAS": "STATISTICS",
	"CRÉDITOS": "CREDITS", "SAIR": "QUIT", "VOLTAR": "BACK", "PAUSAR": "PAUSE",
	"Gráficos": "Graphics", "Resolução": "Resolution", "Texturas": "Textures",
	"Distância de visão": "View distance", "Cada bairro tem sua gangue. Bata em um e o grupo todo reage.": "Every turf has a gang. Hit one and the whole crew answers.",
	"O radar mostra carros, gangues e o norte.": "The radar shows cars, gangs and north.",
	"Se o jogo engasgar, diminua a distância de visão nas opções.": "If the game stutters, lower the view distance in the options.", "Volume dos efeitos": "Effects volume",
	"Volume da música": "Music volume", "Sensibilidade da câmera": "Camera sensitivity",
	"Idioma": "Language", "CONTROLES": "CONTROLS", "Baixo": "Low", "Médio": "Medium",
	"Alto": "High", "Frente": "Forward", "Trás": "Back", "Esquerda": "Left",
	"Direita": "Right", "Correr": "Run", "Pular": "Jump", "Pressione uma tecla": "Press a key",
	"Controle: analógicos movem e olham, A pula, B soca, X ou RB correm, Start pausa.":
		"Gamepad: sticks move and look, A jumps, B punches, X or RB run, Start pauses.",
	"Abrir mapa": "Open map", "Destino": "Destination", "Cancelar destino": "Clear destination",
	"Toque no mapa para marcar o destino": "Tap the map to set a destination", "SAIR DA OFICINA": "LEAVE GARAGE",
	"PULAR CENA": "SKIP SCENE", "Bem-vindo à cidade.": "Welcome to the city.", "Objetivo:": "Objective:",
	"Objetivo concluído": "Objective complete",
	"Encontre uma maneira de sair do aeroporto.": "Find a way out of the airport.",
	"Torre Coastline: voo 207, pista livre para pouso.": "Coastline Tower: flight 207, cleared to land.",
	"Torre Coastline: siga para o portão 2. Bem-vindos.": "Coastline Tower: taxi to gate 2. Welcome.",
	"Interior": "Countryside", "Ação / conversar": "Action / talk", "Buzina": "Horn", "BUZINA": "HORN", "FALAR": "TALK", "PEGAR": "PICK UP",
	"ENTREGAR": "DELIVER", "MISSÃO": "MISSION", "TRABALHO": "JOB", "DESCANSAR": "REST", "COMPRAR": "BUY",
	"CONSERTAR": "REPAIR", "CARRO": "CAR", "CONFIRMAR": "CONFIRM", "PAGAR E SAIR": "PAY AND LEAVE", "SALDO INSUFICIENTE": "NOT ENOUGH MONEY",
	"DESCARTAR E SAIR": "DISCARD AND LEAVE",
	"Dinheiro": "Money", "Missões concluídas": "Missions done", "Trabalhos feitos": "Jobs done",
	"ENTRAR": "ENTER", "ACELERAR": "GAS", "FREIO/RÉ": "BRAKE", "Entrar/sair do carro": "Enter/leave car",
	"JOGAR": "PLAY", "CONFIGURAÇÕES": "SETTINGS", "Configurações": "Settings", "Pausa": "Paused",
	"Continuar": "Resume", "MAPA": "MAP", "Mapa": "Map", "Créditos": "Credits", "Estatísticas": "Statistics",
	"Carregar Jogo": "Load Game", "Novo Jogo": "New Game", "Sair do Jogo": "Quit Game", "SIM": "YES", "NÃO": "NO",
	"Tem certeza que deseja sair?": "Are you sure you want to quit?", "Personagem": "Character",
	"Vídeo": "Video", "Áudio": "Audio", "Controles": "Controls", "MENU PRINCIPAL": "MAIN MENU",
	"Você morreu!": "You died!", "TENTAR NOVAMENTE": "TRY AGAIN", "Carregando...": "Loading...",
	"Dica:": "Tip:", "PULAR INTRODUÇÃO": "SKIP INTRO",
	"PRESSIONE QUALQUER TECLA PARA CONTINUAR": "PRESS ANY KEY TO CONTINUE",
	"Entre em qualquer carro parado ou do trânsito.": "Take any parked or passing car.",
	"Você": "You", "Gangues": "Gangs",
	"VIDA": "HEALTH", "TERRITÓRIO": "TURF", "Soco": "Punch", "SOCO": "PUNCH", "PERSONAGEM": "CHARACTER", "Modelo": "Model",
	"Padrão": "Default", "Clássico": "Classic", "Virar de costas": "Turn around",
	"Sim": "Yes", "Não": "No", "IMPORTAR GLB / GLTF": "IMPORT GLB / GLTF",
	"Modelo importado.": "Model imported.", "Modelo não suportado.": "Unsupported model.",
	"Vazio": "Empty", "Arquivo danificado": "Damaged file", "Partida": "Game",
	"ESCOLHA ONDE SALVAR": "CHOOSE A SAVE SLOT", "APAGAR E COMEÇAR DE NOVO?": "OVERWRITE AND RESTART?",
	"SIM, APAGAR": "YES, OVERWRITE", "Tempo de jogo": "Play time", "Distância percorrida": "Distance walked",
	"Pulos": "Jumps", "Nenhuma partida salva ainda.": "No saved game yet.",
	"Não foi possível salvar.": "Could not save.", "Projeto": "Project", "Motor": "Engine",
	"PREPARANDO SUA JORNADA": "PREPARING YOUR JOURNEY",
	"UMA NOVA COSTA, UMA NOVA HISTÓRIA": "A NEW COAST, A NEW STORY",
	"CORRER": "RUN", "PULAR": "JUMP", "CORRENDO": "RUNNING", "CAMINHANDO": "WALKING", "PARADO": "IDLE",
}

# Phones start lighter. Older saved options are replaced once.
const PHONE := {"quality": 1, "resolution": 1, "distance": 0}

static var path := "user://settings.cfg"
static var values := DEFAULTS.duplicate()
static var keys := {}


static func t(text: String) -> String:
	return ENGLISH.get(text, text) if values.language == "en" else text


static func load_settings() -> void:
	values = DEFAULTS.duplicate()
	keys = {}
	var file := ConfigFile.new()
	file.load(path) # A missing or broken file keeps the defaults.
	for key in DEFAULTS:
		var value = file.get_value("options", key, DEFAULTS[key])
		if typeof(value) != typeof(DEFAULTS[key]):
			continue
		if CHOICES.has(key):
			value = clampi(value, 0, CHOICES[key] - 1)
		elif key == "sfx" or key == "music":
			value = clampf(value, 0.0, 1.0)
		elif key == "sensitivity":
			value = clampf(value, 0.3, 2.5)
		values[key] = value
	if OS.has_feature("mobile") and not file.has_section_key("options", "phone_tuned"):
		values.merge(PHONE, true)
	for action in ACTIONS:
		var code = file.get_value("keys", action, ACTIONS[action][0])
		keys[action] = code if code is int else ACTIONS[action][0]
	_apply_input()


static func save_settings() -> void:
	var file := ConfigFile.new()
	for key in values:
		file.set_value("options", key, values[key])
	if OS.has_feature("mobile"):
		file.set_value("options", "phone_tuned", true)
	for action in keys:
		file.set_value("keys", action, keys[action])
	file.save(path)


## Binding a key already in use swaps the two actions.
static func rebind(action: String, code: int) -> void:
	for other in keys:
		if keys[other] == code:
			keys[other] = keys[action]
	keys[action] = code
	_apply_input()
	save_settings()


static func _apply_input() -> void:
	var pad := {"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0]}
	var buttons := {"jump": [JOY_BUTTON_A], "run": [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER],
		"punch": [JOY_BUTTON_B], "interact": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START], "map": [JOY_BUTTON_BACK], "talk": [JOY_BUTTON_LEFT_SHOULDER], "horn": [JOY_BUTTON_LEFT_STICK], "block": [JOY_BUTTON_RIGHT_STICK]}
	for action in ACTIONS.keys() + ["look_up", "look_down", "look_left", "look_right", "pause"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		InputMap.action_erase_events(action)
		if keys.has(action):
			var key := InputEventKey.new()
			key.physical_keycode = keys[action]
			InputMap.action_add_event(action, key)
		if pad.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.device = -1
			motion.axis = pad[action][0]
			motion.axis_value = pad[action][1]
			InputMap.action_add_event(action, motion)
		for index in buttons.get(action, []):
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = index
			InputMap.action_add_event(action, button)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	InputMap.action_add_event("pause", escape)
	# Godot's built-in UI actions have no A/B gamepad buttons.
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var press := InputEventJoypadButton.new()
		press.device = -1
		press.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], press):
			InputMap.action_add_event(pair[0], press)

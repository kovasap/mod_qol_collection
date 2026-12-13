// Savegame-safe, freely removable persistence for per-brother Build Notes and Stat Priorities.
// Stores plain strings and integers in vanilla `entity.getFlags()` (TagCollection), which is
// natively serialized into save files and harmlessly ignored if this mod is ever removed.
::QoLCollection.BuildNotes <- {
	NotesFlagKey = "QoL_BuildNotes",
	PrioFlagPrefix = "QoL_StatPrio_",
	MaxNotesLength = 500,

	LevelableStats = [
		"Hitpoints",
		"Fatigue",
		"Bravery",
		"Initiative",
		"MeleeSkill",
		"RangeSkill",
		"MeleeDefense",
		"RangeDefense"
	],

	function isValidStatKey( _statKey )
	{
		if (_statKey == null || typeof _statKey != "string")
			return false;

		foreach (k in this.LevelableStats)
		{
			if (k == _statKey)
				return true;
		}
		return false;
	}

	function getNotes( _entity )
	{
		if (_entity == null || !("getFlags" in _entity))
			return "";

		local flags = _entity.getFlags();
		if (flags == null || !flags.has(this.NotesFlagKey))
			return "";

		local val = flags.get(this.NotesFlagKey);
		return typeof val == "string" ? val : "";
	}

	function setNotes( _entity, _text )
	{
		if (_entity == null || !("getFlags" in _entity))
			return "";

		local flags = _entity.getFlags();
		if (flags == null)
			return "";

		local text = (_text != null && typeof _text == "string") ? _text : "";
		if (text.len() > this.MaxNotesLength)
			text = text.slice(0, this.MaxNotesLength);

		if (text.len() == 0)
			flags.remove(this.NotesFlagKey);
		else
			flags.set(this.NotesFlagKey, text);

		return text;
	}

	function getStatPriorities( _entity )
	{
		local ret = {};
		local flags = (_entity != null && ("getFlags" in _entity)) ? _entity.getFlags() : null;

		foreach (k in this.LevelableStats)
		{
			local val = 0;
			if (flags != null)
			{
				local flagKey = this.PrioFlagPrefix + k;
				if (flags.has(flagKey))
				{
					local raw = flags.getAsInt(flagKey);
					if (raw > 0)
						val = 1;
					else if (raw < 0)
						val = -1;
				}
			}
			ret[k] <- val;
		}

		return ret;
	}

	function setStatPriority( _entity, _statKey, _priority )
	{
		if (_entity == null || !("getFlags" in _entity) || !this.isValidStatKey(_statKey))
			return 0;

		local flags = _entity.getFlags();
		if (flags == null)
			return 0;

		local val = 0;
		if (_priority != null)
		{
			local p = _priority.tointeger();
			if (p > 0)
				val = 1;
			else if (p < 0)
				val = -1;
		}

		local flagKey = this.PrioFlagPrefix + _statKey;
		if (val == 0)
			flags.remove(flagKey);
		else
			flags.set(flagKey, val);

		return val;
	}
};

::QoLCollection.HooksMod.hook("scripts/entity/tactical/player", function(q) {
	q.getImagePath = @(__original) { function getImagePath( _ignoreLayers = [] )
	{
		local ret = __original(_ignoreLayers);
		if ("MoraleBars" in ::QoLCollection)
			return ::QoLCollection.MoraleBars.appendWorldSpriteIgnores(ret);
		return ret;
	}}.getImagePath;
});

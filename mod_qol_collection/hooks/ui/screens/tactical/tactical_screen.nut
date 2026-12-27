::QoLCollection.HooksMod.hook("scripts/ui/screens/tactical/tactical_screen", function(q) {
	q.QoL_onActionListMouseEnter <- { function QoL_onActionListMouseEnter()
	{
		::QoLCollection.ActionList.onListMouseEnter();
	}}.QoL_onActionListMouseEnter;

	q.QoL_onActionListMouseLeave <- { function QoL_onActionListMouseLeave()
	{
		::QoLCollection.ActionList.onListMouseLeave();
	}}.QoL_onActionListMouseLeave;

	q.QoL_onActionListRowHoverEnter <- { function QoL_onActionListRowHoverEnter( _data )
	{
		::QoLCollection.ActionList.onRowHoverEnter(_data);
	}}.QoL_onActionListRowHoverEnter;

	q.QoL_onActionListRowHoverLeave <- { function QoL_onActionListRowHoverLeave( _data )
	{
		::QoLCollection.ActionList.onRowHoverLeave(_data);
	}}.QoL_onActionListRowHoverLeave;

	q.QoL_onActionListRowClicked <- { function QoL_onActionListRowClicked( _data )
	{
		::QoLCollection.ActionList.onRowClicked(_data);
	}}.QoL_onActionListRowClicked;

	q.QoL_onSkillBarHoverEnter <- { function QoL_onSkillBarHoverEnter( _data )
	{
		::QoLCollection.ActionList.onSkillBarHoverEnter(_data);
	}}.QoL_onSkillBarHoverEnter;

	q.QoL_onSkillBarHoverLeave <- { function QoL_onSkillBarHoverLeave( _data )
	{
		::QoLCollection.ActionList.onSkillBarHoverLeave(_data);
	}}.QoL_onSkillBarHoverLeave;

	q.QoL_requestMoraleBarsSync <- { function QoL_requestMoraleBarsSync()
	{
		if ("MoraleBars" in ::QoLCollection)
			::QoLCollection.MoraleBars.onRequestSync();
	}}.QoL_requestMoraleBarsSync;

	q.QoL_requestStatusVisualsSync <- { function QoL_requestStatusVisualsSync()
	{
		if ("StatusVisuals" in ::QoLCollection)
			::QoLCollection.StatusVisuals.onRequestSync();
	}}.QoL_requestStatusVisualsSync;

	q.QoL_onTurnOrderButtonHover <- { function QoL_onTurnOrderButtonHover( _hovered )
	{
		if ("MoraleBars" in ::QoLCollection)
			::QoLCollection.MoraleBars.setTurnOrderHoverPreview(_hovered == true);
	}}.QoL_onTurnOrderButtonHover;

	q.QoL_onTurnOrderButtonClick <- { function QoL_onTurnOrderButtonClick()
	{
		if ("MoraleBars" in ::QoLCollection)
			::QoLCollection.MoraleBars.toggleTurnOrderNumbers();
	}}.QoL_onTurnOrderButtonClick;

	q.QoL_onMinimalModeButtonClick <- { function QoL_onMinimalModeButtonClick()
	{
		if ("MoraleBars" in ::QoLCollection)
			::QoLCollection.MoraleBars.toggleMinimalMode();
	}}.QoL_onMinimalModeButtonClick;

	q.QoL_onBagSwapSlotClicked <- { function QoL_onBagSwapSlotClicked( _bagIndex )
	{
		if ("BagSwapBar" in ::QoLCollection)
			::QoLCollection.BagSwapBar.onSlotClicked(_bagIndex);
	}}.QoL_onBagSwapSlotClicked;
});

::QoLCollection.HooksMod.hook("scripts/ui/screens/tactical/tactical_screen", function(q) {
	q.QoL_onBarMouseEnter <- { function QoL_onBarMouseEnter( _data = null )
	{
		::QoLCollection.OneClick.onBarMouseEnter(_data);
	}}.QoL_onBarMouseEnter;

	q.QoL_onBarMouseLeave <- { function QoL_onBarMouseLeave()
	{
		::QoLCollection.OneClick.onBarMouseLeave();
	}}.QoL_onBarMouseLeave;

	q.QoL_onPopupDismiss <- { function QoL_onPopupDismiss()
	{
		::QoLCollection.OneClick.onPopupDismiss();
	}}.QoL_onPopupDismiss;

	q.QoL_onSkillHoverEnter <- { function QoL_onSkillHoverEnter( _data )
	{
		::QoLCollection.OneClick.onSkillHoverEnter(_data);
	}}.QoL_onSkillHoverEnter;

	q.QoL_onSkillHoverLeave <- { function QoL_onSkillHoverLeave( _data )
	{
		::QoLCollection.OneClick.onSkillHoverLeave(_data);
	}}.QoL_onSkillHoverLeave;

	q.QoL_onSkillClicked <- { function QoL_onSkillClicked( _data )
	{
		::QoLCollection.OneClick.onSkillClicked(_data);
	}}.QoL_onSkillClicked;

	q.QoL_onSwapHoverEnter <- { function QoL_onSwapHoverEnter( _data )
	{
		::QoLCollection.OneClick.onSwapHoverEnter(_data);
	}}.QoL_onSwapHoverEnter;

	q.QoL_onSwapHoverLeave <- { function QoL_onSwapHoverLeave()
	{
		::QoLCollection.OneClick.onSwapHoverLeave();
	}}.QoL_onSwapHoverLeave;

	q.QoL_onSwapClicked <- { function QoL_onSwapClicked( _data )
	{
		::QoLCollection.OneClick.onSwapClicked(_data);
	}}.QoL_onSwapClicked;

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
});

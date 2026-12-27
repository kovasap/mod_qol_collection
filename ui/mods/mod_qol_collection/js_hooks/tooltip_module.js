"use strict";

// Position bottom-bar ability tooltips and battlefield character/tile tooltips cleanly on the
// right side of the screen (bottom-right, clear of the combat log, abilities, and target lists).
// Also extends MSU Nested Tooltips' grace delay for those docked battle tooltips so players
// have time to mouse over to them and hover nested tooltips.
var QoL_NestedGraceHooked = false;

function QoL_isDockedBattleTooltipsEnabled()
{
	if (typeof MSU !== 'undefined' && MSU !== null && typeof MSU.getSettingValue === 'function')
	{
		try
		{
			var v = MSU.getSettingValue('mod_qol_collection', 'EnableDockedBattleTooltips');
			if (typeof v === 'boolean')
				return v;
		}
		catch (err)
		{
		}
	}
	return true;
}

function QoL_getDockedTooltipGraceMs()
{
	var ms = 1500;
	if (typeof MSU !== 'undefined' && MSU !== null && typeof MSU.getSettingValue === 'function')
	{
		try
		{
			var v = MSU.getSettingValue('mod_qol_collection', 'DockedTooltipGraceMs');
			if (typeof v === 'number' && !isNaN(v) && v >= 300)
				ms = v;
		}
		catch (err)
		{
		}
	}
	return ms;
}

function QoL_ensureNestedTooltipGraceHook()
{
	if (QoL_NestedGraceHooked)
		return;
	if (typeof MSU === 'undefined' || MSU === null || !MSU.NestedTooltip || !MSU.NestedTooltip.Events || !MSU.NestedTooltip.Events.__TimerDelayGetters)
		return;

	QoL_NestedGraceHooked = true;
	var getters = MSU.NestedTooltip.Events.__TimerDelayGetters;
	var origGrace = getters.GRACE;

	getters.GRACE = function()
	{
		var baseDelay = (typeof origGrace === 'function') ? origGrace.call(getters) : 300;
		try
		{
			var stack = MSU.NestedTooltip.TooltipStack.getStack();
			if (stack && stack.length === 1 && stack[0] && stack[0].tooltipContainer && stack[0].tooltipContainer.data('qol-docked-tactical') === true)
			{
				if (TooltipModule.prototype.QoL_isTacticalScreenVisible())
				{
					return Math.max(baseDelay, QoL_getDockedTooltipGraceMs());
				}
			}
		}
		catch (err)
		{
		}
		return baseDelay;
	};
}

TooltipModule.prototype.QoL_isTacticalScreenVisible = function()
{
	if (QoLCollection.ActiveTacticalScreen === null && QoLCollection.ActiveActionList === null)
		return false;

	var tacticalScreen = $('.tactical-screen');
	return tacticalScreen.length > 0 && tacticalScreen.hasClass('display-block');
};

TooltipModule.prototype.QoL_shouldDockBottomRight = function( _targetDIV, _data )
{
	if (!QoL_isDockedBattleTooltipsEnabled())
		return false;
	if (!this.QoL_isTacticalScreenVisible())
		return false;

	if (_targetDIV !== undefined && _targetDIV !== null)
	{
		// Never dock nested sub-tooltips triggered from inside an existing tooltip
		if (_targetDIV.hasClass('msu-nested-tooltip-source') || _targetDIV.closest('.msu-nested-tooltip').length > 0)
			return false;

		if (_targetDIV.hasClass('l-skill') || _targetDIV.hasClass('skill') || _targetDIV.hasClass('qol-sb-target'))
			return true;

		if (_targetDIV.closest('.turnsequencebar-module .skills-container').length > 0)
			return true;
	}

	if (_data !== undefined && _data !== null)
	{
		if (_data.contentType === 'skill')
			return true;

		if (_data.contentType === 'ui-element' && typeof _data.elementId === 'string' && _data.elementId.indexOf('qol_skill:') === 0)
			return true;
	}

	return false;
};

TooltipModule.prototype.QoL_shouldDockFarLeft = function( _targetDIV, _data )
{
	if (!QoL_isDockedBattleTooltipsEnabled())
		return false;
	if (!this.QoL_isTacticalScreenVisible())
		return false;

	if (_targetDIV !== undefined && _targetDIV !== null)
	{
		if (_targetDIV.hasClass('msu-nested-tooltip-source') || _targetDIV.closest('.msu-nested-tooltip').length > 0)
			return false;
	}

	if (this.QoL_shouldDockBottomRight(_targetDIV, _data))
		return false;

	if (_data === undefined || _data === null)
		return false;

	var ct = _data.contentType;
	if (ct === 'tile-entity' || ct === 'tile' || ct === 'entity')
		return true;

	if (_targetDIV !== undefined && _targetDIV !== null && (_targetDIV.hasClass('qol-bar-btn') || _targetDIV.hasClass('qol-al-row')))
		return true;

	return false;
};

TooltipModule.prototype.QoL_getCombatLogRect = function()
{
	return QoLCollection.getCombatLogRect();
};

TooltipModule.prototype.QoL_getAbsoluteCharacterRects = function( _viewW, _viewH )
{
	var raw = QoLCollection.CharacterRects;
	if (!jQuery.isArray(raw) || raw.length === 0)
		return [];

	var cx = _viewW / 2;
	var cy = _viewH / 2;
	var out = [];
	for (var i = 0; i < raw.length; ++i)
	{
		var r = raw[i];
		var left = cx + r.left;
		var top = cy + r.top;
		// Skip characters completely off-screen
		if (left + r.width < 0 || left > _viewW || top + r.height < 0 || top > _viewH)
			continue;
		out.push({
			left: left,
			top: top,
			width: r.width,
			height: r.height
		});
	}
	return out;
};

TooltipModule.prototype.QoL_avoidAbilityMenus = function()
{
	if (this.mContainer === null || this.mParent === null)
		return;

	var viewW = this.mParent.width();
	var viewH = this.mParent.height();
	var tipW = this.mContainer.outerWidth(true);
	var tipH = this.mContainer.outerHeight(true);
	var menuRects = [];
	if (QoLCollection.ActiveActionList !== null)
		menuRects = menuRects.concat(QoLCollection.ActiveActionList.getVisibleMenuRects());

	if ((this.mQoL_DockBottomRight === true || this.mQoL_DockFarLeft === true) && this.QoL_isTacticalScreenVisible())
	{
		var margin = 12;
		var topSafe = 68;
		var brLeft = Math.max(margin, viewW - tipW - margin);
		var brTop = Math.max(topSafe, viewH - tipH - margin);
		this.mContainer.css({
			left: Math.round(brLeft) + 'px',
			top: Math.round(brTop) + 'px'
		});
		return;
	}

	if (menuRects.length === 0)
		return;

	var origRect = this.mQoL_LastOrigRect;
	if (origRect === undefined || origRect === null)
	{
		origRect = {
			left: parseFloat(this.mContainer.css('left')) || 0,
			top: parseFloat(this.mContainer.css('top')) || 0,
			width: tipW,
			height: tipH
		};
	}

	var best = QoLCollection.Layout.findNonOverlappingTooltipPos(
		origRect,
		this.mQoL_LastAnchorRect || null,
		menuRects,
		viewW,
		viewH
	);

	if (best !== null)
	{
		this.mContainer.css({
			left: Math.round(best.left) + 'px',
			top: Math.round(best.top) + 'px'
		});
	}
};

QoLCollection.Hooks.TooltipModule_setupUITooltip = TooltipModule.prototype.setupUITooltip;
TooltipModule.prototype.setupUITooltip = function( _targetDIV, _data )
{
	QoLCollection.Hooks.TooltipModule_setupUITooltip.call(this, _targetDIV, _data);

	if (_targetDIV === undefined || _targetDIV === null || this.mContainer === null)
		return;

	var targetOffset = _targetDIV.offset();
	this.mQoL_LastAnchorRect = (targetOffset !== undefined && targetOffset !== null) ? {
		left: targetOffset.left,
		top: targetOffset.top,
		width: _targetDIV.outerWidth(true),
		height: _targetDIV.outerHeight(true)
	} : null;

	this.mQoL_LastOrigRect = {
		left: parseFloat(this.mContainer.css('left')) || 0,
		top: parseFloat(this.mContainer.css('top')) || 0,
		width: this.mContainer.outerWidth(true),
		height: this.mContainer.outerHeight(true)
	};

	this.mQoL_DockBottomRight = this.QoL_shouldDockBottomRight(_targetDIV, _data);
	this.mQoL_DockFarLeft = this.QoL_shouldDockFarLeft(_targetDIV, _data);
	this.mContainer.data('qol-docked-tactical', (this.mQoL_DockBottomRight === true || this.mQoL_DockFarLeft === true));
	QoL_ensureNestedTooltipGraceHook();
	this.QoL_avoidAbilityMenus();
};

QoLCollection.Hooks.TooltipModule_setupTileTooltip = TooltipModule.prototype.setupTileTooltip;
TooltipModule.prototype.setupTileTooltip = function()
{
	QoLCollection.Hooks.TooltipModule_setupTileTooltip.call(this);

	if (this.mContainer === null)
		return;

	this.mQoL_LastAnchorRect = {
		left: this.mLastMouseX - 8,
		top: this.mLastMouseY - 8,
		width: 24,
		height: 24
	};

	this.mQoL_LastOrigRect = {
		left: parseFloat(this.mContainer.css('left')) || 0,
		top: parseFloat(this.mContainer.css('top')) || 0,
		width: this.mContainer.outerWidth(true),
		height: this.mContainer.outerHeight(true)
	};

	this.mQoL_DockBottomRight = false;
	this.mQoL_DockFarLeft = this.QoL_shouldDockFarLeft(null, this.mCurrentData);
	this.mContainer.data('qol-docked-tactical', this.mQoL_DockFarLeft === true);
	QoL_ensureNestedTooltipGraceHook();
	this.QoL_avoidAbilityMenus();
};

QoL_ensureNestedTooltipGraceHook();

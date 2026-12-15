"use strict";

QoLCollection.Hooks.TacticalScreen_createDIV = TacticalScreen.prototype.createDIV;
TacticalScreen.prototype.createDIV = function( _parentDiv )
{
	QoLCollection.Hooks.TacticalScreen_createDIV.call(this, _parentDiv);

	var self = this;

	// Ability bar mounts directly on .root-screen (z-index above .tooltip-screen)
	this.mQoL_AbilityBar = new QoL_AbilityBar({
		onBarMouseEnter: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onBarMouseEnter', _data);
		},
		onBarMouseLeave: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onBarMouseLeave');
		},
		onPopupDismiss: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onPopupDismiss');
		},
		onSkillHoverEnter: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSkillHoverEnter', _data);
		},
		onSkillHoverLeave: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSkillHoverLeave', _data);
		},
		onSkillClicked: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSkillClicked', _data);
		},
		onSwapHoverEnter: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSwapHoverEnter', _data);
		},
		onSwapHoverLeave: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSwapHoverLeave');
		},
		onSwapClicked: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onSwapClicked', _data);
		}
	});
	this.mQoL_AbilityBar.create(this.mContainer);

	// Action List & Translucent Pie Chart mounts directly on .root-screen (z-index above .tooltip-screen)
	this.mQoL_ActionList = new QoL_ActionList({
		onListMouseEnter: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListMouseEnter');
		},
		onListMouseLeave: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListMouseLeave');
		},
		onRowHoverEnter: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowHoverEnter', _data);
		},
		onRowHoverLeave: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowHoverLeave', _data);
		},
		onRowClicked: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowClicked', _data);
		}
	});
	this.mQoL_ActionList.create(this.mContainer);

	QoLCollection.ActiveTacticalScreen = this;

	this.mQoL_HitchanceOverlay = new QoL_HitchanceOverlay();
	this.mQoL_HitchanceOverlay.create(this.mContainer);

	this.mQoL_MoraleBars = new QoL_MoraleBars(function()
	{
		if (self.mSQHandle !== null)
			SQ.call(self.mSQHandle, 'QoL_requestMoraleBarsSync');
	});
	this.mQoL_MoraleBars.create(this.mContainer);

	this.mQoL_StatusOverlay = new QoL_StatusOverlay();
	this.mQoL_StatusOverlay.create(this.mContainer);
};

QoLCollection.Hooks.TacticalScreen_show = TacticalScreen.prototype.show;
TacticalScreen.prototype.show = function()
{
	QoLCollection.Hooks.TacticalScreen_show.call(this);

	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
	{
		this.mQoL_MoraleBars.refreshCenter();
		this.mQoL_MoraleBars.applyAllTransforms();
	}
};

QoLCollection.Hooks.TacticalScreen_hide = TacticalScreen.prototype.hide;
TacticalScreen.prototype.hide = function()
{
	if (this.mQoL_AbilityBar !== null && this.mQoL_AbilityBar !== undefined)
		this.mQoL_AbilityBar.hideAll();
	if (this.mQoL_ActionList !== null && this.mQoL_ActionList !== undefined)
		this.mQoL_ActionList.hide();
	if (this.mQoL_HitchanceOverlay !== null && this.mQoL_HitchanceOverlay !== undefined)
		this.mQoL_HitchanceOverlay.clear();
	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
		this.mQoL_MoraleBars.clear();
	if (this.mQoL_StatusOverlay !== null && this.mQoL_StatusOverlay !== undefined)
		this.mQoL_StatusOverlay.clear();
	QoLCollection.CharacterRects = [];

	QoLCollection.Hooks.TacticalScreen_hide.call(this);
};

QoLCollection.Hooks.TacticalScreen_destroyDIV = TacticalScreen.prototype.destroyDIV;
TacticalScreen.prototype.destroyDIV = function()
{
	if (QoLCollection.ActiveTacticalScreen === this)
		QoLCollection.ActiveTacticalScreen = null;
	QoLCollection.CharacterRects = [];
	if (this.mQoL_AbilityBar !== null && this.mQoL_AbilityBar !== undefined)
	{
		this.mQoL_AbilityBar.destroy();
		this.mQoL_AbilityBar = null;
	}
	if (this.mQoL_ActionList !== null && this.mQoL_ActionList !== undefined)
	{
		this.mQoL_ActionList.destroy();
		this.mQoL_ActionList = null;
	}
	if (this.mQoL_HitchanceOverlay !== null && this.mQoL_HitchanceOverlay !== undefined)
	{
		this.mQoL_HitchanceOverlay.destroy();
		this.mQoL_HitchanceOverlay = null;
	}
	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
	{
		this.mQoL_MoraleBars.destroy();
		this.mQoL_MoraleBars = null;
	}
	if (this.mQoL_StatusOverlay !== null && this.mQoL_StatusOverlay !== undefined)
	{
		this.mQoL_StatusOverlay.destroy();
		this.mQoL_StatusOverlay = null;
	}
	QoLCollection.Hooks.TacticalScreen_destroyDIV.call(this);
};

// Squirrel -> JS endpoints: Hit-Chance Overlay
TacticalScreen.prototype.QoL_setHitchanceLabels = function( _labels )
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.setLabels(_labels);
};

TacticalScreen.prototype.QoL_updateHitchancePositions = function( _positions )
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_clearHitchanceLabels = function()
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.clear();
};

// Squirrel -> JS endpoints: One-Click Ability Menus
TacticalScreen.prototype.QoL_setAbilityMenus = function( _menus )
{
	if (this.mQoL_AbilityBar !== null)
		this.mQoL_AbilityBar.setMenus(_menus);
};

TacticalScreen.prototype.QoL_updateAbilityMenuPositions = function( _positions )
{
	if (this.mQoL_AbilityBar !== null)
		this.mQoL_AbilityBar.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_hideAbilityMenus = function()
{
	if (this.mQoL_AbilityBar !== null)
		this.mQoL_AbilityBar.hideAll();
};

TacticalScreen.prototype.QoL_setCharacterRects = function( _rects )
{
	QoLCollection.CharacterRects = jQuery.isArray(_rects) ? _rects : [];
	if (this.mQoL_AbilityBar !== null && this.mQoL_AbilityBar !== undefined)
		this.mQoL_AbilityBar.layoutMenus();
	QoLCollection.repositionActiveTooltip();
};

// Squirrel -> JS endpoints: Tactical Status & Turn Order Overlay
TacticalScreen.prototype.QoL_setStatusOverlays = function( _entries )
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.setOverlays(_entries);
};

TacticalScreen.prototype.QoL_updateStatusOverlayPositions = function( _positions )
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_clearStatusOverlays = function()
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.clear();
};

// Squirrel -> JS endpoints: Compact Morale-Flag Health & Armor Bars
TacticalScreen.prototype.QoL_setMoraleBars = function( _entries )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.setEntries(_entries);
};

TacticalScreen.prototype.QoL_updateMoraleBarPositions = function( _positions )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_updateMoraleBarCamera = function( _cam )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.updateCamera(_cam);
};

TacticalScreen.prototype.QoL_clearMoraleBars = function()
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.clear();
};

// Squirrel -> JS endpoints: Action List & Target Pie Chart
TacticalScreen.prototype.QoL_setActionList = function( _data )
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.setData(_data);
};

TacticalScreen.prototype.QoL_setActionListTargetFocus = function( _focus )
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.setTargetFocus(_focus);
};

TacticalScreen.prototype.QoL_hideActionList = function()
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.hide();
};

// Hook bottom Turn Sequence Bar skill icons to live-preview enemy hit/damage overlays
// on skill hover and keep skill-bar target columns aligned when skills rebuild.
if (typeof TacticalScreenTurnSequenceBarModule !== 'undefined')
{
	QoLCollection.Hooks.TSB_addSkillToList = TacticalScreenTurnSequenceBarModule.prototype.addSkillToList;
	TacticalScreenTurnSequenceBarModule.prototype.addSkillToList = function( _entity, _skill, _label )
	{
		QoLCollection.Hooks.TSB_addSkillToList.call(this, _entity, _skill, _label);

		if (this.mSkillsContainer === null || _skill === null || _skill === undefined)
			return;

		var lastSkill = this.mSkillsContainer.find('.l-skill:last .skill');
		if (lastSkill.length > 0)
		{
			var entityId = _entity.id;
			var skillId = _skill.id;

			lastSkill.on('mouseenter.qolskill', function()
			{
				var ts = QoLCollection.ActiveTacticalScreen;
				if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				{
					SQ.call(ts.mSQHandle, 'QoL_onSkillBarHoverEnter', {
						entityId: entityId,
						skillId: skillId
					});
				}
			});

			lastSkill.on('mouseleave.qolskill', function()
			{
				var ts = QoLCollection.ActiveTacticalScreen;
				if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				{
					SQ.call(ts.mSQHandle, 'QoL_onSkillBarHoverLeave', {
						entityId: entityId,
						skillId: skillId
					});
				}
			});
		}

		if (QoLCollection.ActiveActionList !== null)
			QoLCollection.ActiveActionList.scheduleLayout();
	};

	QoLCollection.Hooks.TSB_showStatsPanel = TacticalScreenTurnSequenceBarModule.prototype.showStatsPanel;
	TacticalScreenTurnSequenceBarModule.prototype.showStatsPanel = function( _show, _instant )
	{
		if (this.mQoL_StatsWatchdog !== undefined && this.mQoL_StatsWatchdog !== null)
		{
			clearTimeout(this.mQoL_StatsWatchdog);
			this.mQoL_StatsWatchdog = null;
		}

		// Prevent a still-running fade-out animation's `complete` callback from firing during
		// velocity("finish", true) and re-adding `display-none` onto the bro's stats panel.
		if (_show === true && (_instant === undefined || typeof(_instant) !== 'boolean'))
		{
			var panels = [
				this.mStatsContainer,
				this.mEndTurnButtonContainer,
				this.mEndTurnAllButtonContainer,
				this.mWaitTurnButtonContainer,
				this.mWaitTurnAllButtonContainer,
				this.mSkillsContainer
			];
			for (var i = 0; i < panels.length; ++i)
			{
				var p = panels[i];
				if (p !== null && p !== undefined && p.length > 0)
				{
					p.velocity('stop', true);
					p.removeClass('display-none').addClass('display-block');
				}
			}
		}

		QoLCollection.Hooks.TSB_showStatsPanel.call(this, _show, _instant);
	};

	QoLCollection.Hooks.TSB_showEntitySkillbar = TacticalScreenTurnSequenceBarModule.prototype.showEntitySkillbar;
	TacticalScreenTurnSequenceBarModule.prototype.showEntitySkillbar = function( _show )
	{
		if (this.mQoL_StatsWatchdog !== undefined && this.mQoL_StatsWatchdog !== null)
		{
			clearTimeout(this.mQoL_StatsWatchdog);
			this.mQoL_StatsWatchdog = null;
		}

		if (_show === true && this.mSkillsContainer !== null && this.mSkillsContainer !== undefined)
		{
			this.mSkillsContainer.removeClass('display-none').addClass('display-block');
		}

		QoLCollection.Hooks.TSB_showEntitySkillbar.call(this, _show);

		// When a player bro's abilities are shown at battle start, ensure the name & stats panel
		// to the left of the abilities was not left hidden by a rapid enemy-turn fade-out race.
		if (_show === true && this.mStatsContainer !== null && this.mStatsContainer !== undefined)
		{
			if (this.mStatsContainer.hasClass('display-none'))
			{
				this.showStatsPanel(true);
			}

			var self = this;
			this.mQoL_StatsWatchdog = setTimeout(function()
			{
				self.mQoL_StatsWatchdog = null;
				if (self.mStatsContainer === null || self.mSkillsContainer === null)
					return;
				var hasSkills = self.mSkillsContainer.find('.l-skill').length > 0;
				var skillsVisible = hasSkills && !self.mSkillsContainer.hasClass('display-none') && parseFloat(self.mSkillsContainer.css('opacity')) > 0.5;
				if (!skillsVisible)
					return;
				var statsHidden = self.mStatsContainer.hasClass('display-none') || parseFloat(self.mStatsContainer.css('opacity')) < 0.5;
				if (statsHidden)
				{
					self.showStatsPanel(true, true);
				}
			}, 280);
		}

		if (QoLCollection.ActiveActionList !== null)
		{
			if (_show)
				QoLCollection.ActiveActionList.scheduleLayout();
			else
				QoLCollection.ActiveActionList.hide();
		}
	};
}

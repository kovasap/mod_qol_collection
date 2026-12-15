"use strict";

// Renders turn order numbers, waited indicators, and active status/injury icons
// on each visible character during tactical combat (Bottom Row or Left Column layout).
var QoL_StatusOverlay = function()
{
	this.mContainer = null;
	this.mItems = {};
};

QoL_StatusOverlay.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-status-overlay no-pointer-events"/>').css('pointer-events', 'none');
	_parentDiv.append(this.mContainer);
};

QoL_StatusOverlay.prototype.destroy = function()
{
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_StatusOverlay.prototype.getEffectiveScale = function( _baseScale, _zoom )
{
	var base = (_baseScale !== undefined && _baseScale !== null && _baseScale > 0) ? _baseScale : 1.0;
	var z = (_zoom !== undefined && _zoom !== null && _zoom > 0) ? _zoom : 1.0;
	var eff = base / z;
	if (eff < 0.4) eff = 0.4;
	if (eff > 2.0) eff = 2.0;
	return eff;
};

QoL_StatusOverlay.prototype.positionEntry = function( _entry, _centerX, _centerY )
{
	var effScale = this.getEffectiveScale(_entry.scale, _entry.zoom);
	var el = _entry.el;

	if (Math.abs(effScale - 1.0) > 0.001)
	{
		el.css({
			'-webkit-transform-origin': '0 0',
			'transform-origin': '0 0',
			'-webkit-transform': 'scale(' + effScale + ')',
			'transform': 'scale(' + effScale + ')'
		});
	}
	else
	{
		el.css({
			'-webkit-transform': '',
			'transform': ''
		});
	}

	var w = el.outerWidth() * effScale;
	var h = el.outerHeight() * effScale;
	var left, top;
	if (_entry.layout === 'left')
	{
		left = _centerX + _entry.x - w;
		top = _centerY + _entry.y;
	}
	else if (_entry.layout === 'top')
	{
		left = _centerX + _entry.x - (w / 2);
		top = _centerY + _entry.y - h;
	}
	else
	{
		left = _centerX + _entry.x - (w / 2);
		top = _centerY + _entry.y;
	}

	el.css({
		left: Math.round(left) + 'px',
		top: Math.round(top) + 'px'
	});
};

QoL_StatusOverlay.prototype.removeEntry = function( _id )
{
	var entry = this.mItems[_id];
	if (entry === undefined)
		return;

	entry.el.remove();
	delete this.mItems[_id];
};

QoL_StatusOverlay.prototype.setOverlays = function( _entries )
{
	if (this.mContainer === null || !jQuery.isArray(_entries))
		return;

	var centerX = this.mContainer.width() / 2;
	var centerY = this.mContainer.height() / 2;
	var keep = {};

	for (var i = 0; i < _entries.length; ++i)
	{
		var item = _entries[i];
		keep[item.id] = true;

		var layout = (item.layout === 'left') ? 'left' : (item.layout === 'top' ? 'top' : 'bottom');
		var icons = jQuery.isArray(item.icons) ? item.icons : [];
		var sig = layout + '|' + item.turnOrder + '|' + item.role + '|' + (item.waited === true ? 'W' : '') + '|' + icons.join(',');

		var entry = this.mItems[item.id];
		if (entry === undefined)
		{
			var strip = $('<div class="qol-status-strip"/>');
			this.mContainer.append(strip);
			entry = {
				id: item.id,
				el: strip,
				sig: '',
				x: item.x,
				y: item.y,
				layout: layout,
				scale: item.scale,
				zoom: item.zoom
			};
			this.mItems[item.id] = entry;
		}

		if (entry.sig !== sig)
		{
			entry.sig = sig;
			var el = entry.el;
			el.empty();
			el.removeClass('qol-layout-left qol-layout-top qol-layout-bottom');
			el.addClass(layout === 'left' ? 'qol-layout-left' : (layout === 'top' ? 'qol-layout-top' : 'qol-layout-bottom'));

			// 1. First element: Turn order number badge
			var turnText = (item.turnOrder !== undefined && item.turnOrder !== null && item.turnOrder > 0) ? ('' + item.turnOrder) : '\u2013';
			var turnBadge = $('<div class="qol-turn-badge"/>').text(turnText);
			if (item.turnOrder <= 0)
				turnBadge.addClass('qol-turn-done');
			else if (item.role === 'active')
				turnBadge.addClass('qol-role-active');
			else if (item.role === 'player')
				turnBadge.addClass('qol-role-player');
			else if (item.role === 'ally')
				turnBadge.addClass('qol-role-ally');
			else
				turnBadge.addClass('qol-role-enemy');
			el.append(turnBadge);

			// 2. Waited indicator icon
			if (item.waited === true)
			{
				var waitWrap = $('<div class="qol-status-icon-wrap qol-waited-icon"/>');
				waitWrap.append($('<img class="qol-status-icon"/>').attr('src', Path.GFX + 'ui/skin/icon_wait.png'));
				el.append(waitWrap);
			}

			// 3. Active status effects & temporary/semi injuries
			for (var j = 0; j < icons.length; ++j)
			{
				var iconWrap = $('<div class="qol-status-icon-wrap"/>');
				iconWrap.append($('<img class="qol-status-icon"/>').attr('src', Path.GFX + icons[j]));
				el.append(iconWrap);
			}
		}

		if (item.opacity !== undefined && item.opacity !== null)
			entry.el.css('opacity', item.opacity);

		entry.x = item.x;
		entry.y = item.y;
		entry.layout = layout;
		entry.scale = item.scale;
		entry.zoom = item.zoom;
		this.positionEntry(entry, centerX, centerY);
	}

	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeEntry(_id);
	});
};

QoL_StatusOverlay.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions))
		return;

	var centerX = this.mContainer.width() / 2;
	var centerY = this.mContainer.height() / 2;

	for (var i = 0; i < _positions.length; ++i)
	{
		var p = _positions[i];
		var entry = this.mItems[p.id];
		if (entry !== undefined)
		{
			entry.x = p.x;
			entry.y = p.y;
			if (p.zoom !== undefined && p.zoom !== null)
				entry.zoom = p.zoom;
			this.positionEntry(entry, centerX, centerY);
		}
	}
};

QoL_StatusOverlay.prototype.clear = function()
{
	if (this.mContainer !== null)
		this.mContainer.empty();
	this.mItems = {};
};

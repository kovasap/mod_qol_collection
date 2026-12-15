"use strict";

// Hardened-style bold colored hit-chance numbers shown directly over enemies.
// Always pointer-events: none so it never intercepts clicks or tile hover.
var QoL_HitchanceOverlay = function()
{
	this.mContainer = null;
	this.mLabels = {};
};

QoL_HitchanceOverlay.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-hitchance-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'pointer-events': 'none'
	});
	_parentDiv.prepend(this.mContainer);
};

QoL_HitchanceOverlay.prototype.destroy = function()
{
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_HitchanceOverlay.prototype.createLabel = function( _id )
{
	var label = $('<div class="qol-hitchance-label no-pointer-events"/>').css('pointer-events', 'none');
	this.mContainer.append(label);
	this.mLabels[_id] = label;
	return label;
};

QoL_HitchanceOverlay.prototype.removeLabel = function( _id )
{
	var label = this.mLabels[_id];
	if (label === undefined)
		return;

	label.remove();
	delete this.mLabels[_id];
};

QoL_HitchanceOverlay.prototype.positionLabels = function( _items )
{
	var i, label, pos;

	for (i = 0; i < _items.length; ++i)
	{
		label = _items[i].label;
		pos = _items[i].pos;
		label.toggleClass('qol-hidden', !pos.visible);
		if (!pos.visible)
			continue;

		var fontSize = 1.35 * pos.scale;
		if (label.data('qol-font-size') !== fontSize)
		{
			label.data('qol-font-size', fontSize);
			label.css('font-size', fontSize + 'rem');
			label.removeData('qol-size');
		}
	}

	var centerX = this.mContainer.width() / 2;
	var centerY = this.mContainer.height() / 2;
	var layouts = [];

	for (i = 0; i < _items.length; ++i)
	{
		if (!_items[i].pos.visible)
			continue;

		label = _items[i].label;
		var size = label.data('qol-size');
		if (size === undefined)
		{
			size = {
				width: label.outerWidth(),
				height: label.outerHeight()
			};
			label.data('qol-size', size);
		}
		layouts.push({ label: label, pos: _items[i].pos, size: size });
	}

	for (i = 0; i < layouts.length; ++i)
	{
		pos = layouts[i].pos;
		var sz = layouts[i].size;
		// Anchor at bottom-right corner of the character portrait (on top of the morale flag)
		var left = Math.round(centerX + pos.x - sz.width);
		var top = Math.round(centerY + pos.y - sz.height);
		layouts[i].label.css({ left: left + 'px', top: top + 'px' });
	}
};

QoL_HitchanceOverlay.prototype.setLabels = function( _labels )
{
	if (this.mContainer === null || !jQuery.isArray(_labels))
		return;

	var keep = {};
	var items = [];
	for (var i = 0; i < _labels.length; ++i)
	{
		var data = _labels[i];
		keep[data.id] = true;

		var label = this.mLabels[data.id];
		if (label === undefined)
			label = this.createLabel(data.id);

		var hasHC = (data.hitchance !== null && data.hitchance !== undefined);
		if (!hasHC)
			continue;

		var isAlly = (data.isAlly === true);
		var sig = data.hitchance + '|' + (isAlly ? '1' : '0');

		if (label.data('qol-sig') !== sig)
		{
			label.data('qol-sig', sig);
			label.empty();

			var hcLine = $('<div class="qol-hc-line no-pointer-events"/>')
				.text(data.hitchance + '%')
				.css({
					color: QoLCollection.getHitchanceColor(data.hitchance, isAlly),
					'pointer-events': 'none'
				});
			label.append(hcLine);
			label.removeData('qol-size');
		}

		if (data.opacity !== undefined && data.opacity !== null)
			label.css('opacity', data.opacity);
		label.toggleClass('qol-is-preview', data.isPreview === true);
		label.toggleClass('qol-is-ally', isAlly);

		items.push({ label: label, pos: data });
	}

	this.positionLabels(items);

	var self = this;
	Object.keys(this.mLabels).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeLabel(_id);
	});
};

QoL_HitchanceOverlay.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions))
		return;

	var items = [];
	for (var i = 0; i < _positions.length; ++i)
	{
		var label = this.mLabels[_positions[i].id];
		if (label !== undefined)
			items.push({ label: label, pos: _positions[i] });
	}
	this.positionLabels(items);
};

QoL_HitchanceOverlay.prototype.clear = function()
{
	var self = this;
	Object.keys(this.mLabels).forEach(function( _id )
	{
		self.removeLabel(_id);
	});
};

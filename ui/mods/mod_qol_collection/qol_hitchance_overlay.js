"use strict";

// Hardened-style bold colored hit-chance numbers shown directly over enemies.
// Always pointer-events: none so it never intercepts clicks or tile hover.
var QoL_HitchanceOverlay = function()
{
	this.mContainer = null;
	this.mLabels = {};
	this.mLabelCount = 0;
	this.mBaseRects = {};
	this.mCursorX = -9999;
	this.mCursorY = -9999;
	this.mMouseMoveHandler = null;
};

QoL_HitchanceOverlay.prototype.create = function( _parentDiv )
{
	var self = this;
	this.mContainer = $('<div class="qol-hitchance-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'pointer-events': 'none'
	});
	_parentDiv.prepend(this.mContainer);

	this.mMouseMoveHandler = function( _e )
	{
		if (_e === null || _e === undefined)
			return;
		self.mCursorX = _e.clientX;
		self.mCursorY = _e.clientY;
		self.applyCursorDodge();
	};
	$(document).on('mousemove.qolhc', this.mMouseMoveHandler);
};

QoL_HitchanceOverlay.prototype.destroy = function()
{
	if (this.mMouseMoveHandler !== null)
	{
		$(document).off('mousemove.qolhc', this.mMouseMoveHandler);
		this.mMouseMoveHandler = null;
	}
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
	if (this.mLabels[_id] === undefined)
		this.mLabelCount += 1;
	this.mLabels[_id] = label;
	return label;
};

QoL_HitchanceOverlay.prototype.removeLabel = function( _id )
{
	var label = this.mLabels[_id];
	if (label !== undefined)
	{
		label.remove();
		delete this.mLabels[_id];
		if (this.mLabelCount > 0)
			this.mLabelCount -= 1;
	}
	delete this.mBaseRects[_id];
};

// Shifts a label clear of the cursor so Battle Brothers' Coherent UI pixel-alpha hit test
// always sees alpha == 0 under the mouse (Cursor.isOverUI() == false) and clicks pass straight through.
QoL_HitchanceOverlay.prototype.applyLabelPosition = function( _label, _rect )
{
	if (!_rect || !_rect.visible)
		return;

	var left = _rect.left;
	var top = _rect.top;
	var cx = this.mCursorX;
	var cy = this.mCursorY;
	var pad = 16;

	if (cx >= _rect.left - pad && cx <= _rect.left + _rect.width + pad
		&& cy >= _rect.top - pad && cy <= _rect.top + _rect.height + pad)
	{
		var dodgeTop = Math.round(cy - _rect.height - 20);
		if (dodgeTop < 6)
			dodgeTop = Math.round(cy + 24);
		top = dodgeTop;
	}

	if (_rect.lastLeft !== left || _rect.lastTop !== top)
	{
		_rect.lastLeft = left;
		_rect.lastTop = top;
		_label.css({ left: left + 'px', top: top + 'px' });
	}
};

QoL_HitchanceOverlay.prototype.applyCursorDodge = function()
{
	if (this.mLabelCount === 0)
		return;
	var ids = Object.keys(this.mLabels);
	for (var i = 0; i < ids.length; ++i)
	{
		var id = ids[i];
		var rect = this.mBaseRects[id];
		if (rect !== undefined && rect.visible)
			this.applyLabelPosition(this.mLabels[id], rect);
	}
};

QoL_HitchanceOverlay.prototype.updateCursor = function( _pos )
{
	if (_pos === null || _pos === undefined)
		return;
	this.mCursorX = _pos.x;
	this.mCursorY = _pos.y;
	this.applyCursorDodge();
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
		{
			if (this.mBaseRects[pos.id] !== undefined)
				this.mBaseRects[pos.id].visible = false;
			continue;
		}

		var fontSize = 1.35 * pos.scale;
		if (label.data('qol-font-size') !== fontSize)
		{
			label.data('qol-font-size', fontSize);
			label.css('font-size', fontSize + 'rem');
			label.removeData('qol-size');
		}
	}

	var el = (this.mContainer !== null && this.mContainer.length > 0) ? this.mContainer[0] : null;
	var viewW = (el !== null && el.clientWidth > 0) ? el.clientWidth : (window.innerWidth || this.mContainer.width() || 1280);
	var viewH = (el !== null && el.clientHeight > 0) ? el.clientHeight : (window.innerHeight || this.mContainer.height() || 720);
	var centerX = viewW * 0.5;
	var centerY = viewH * 0.5;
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
		var prev = this.mBaseRects[pos.id];
		var rect = {
			left: left,
			top: top,
			width: sz.width,
			height: sz.height,
			visible: true,
			lastLeft: (prev !== undefined) ? prev.lastLeft : null,
			lastTop: (prev !== undefined) ? prev.lastTop : null
		};
		this.mBaseRects[pos.id] = rect;
		this.applyLabelPosition(layouts[i].label, rect);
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

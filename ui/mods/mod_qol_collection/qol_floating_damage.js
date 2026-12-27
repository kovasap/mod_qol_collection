"use strict";

// World-anchored floating damage % numbers spawned whenever an attack lands.
// Shows the percentage of remaining armor (silver-grey) and remaining health (red / lethal gold)
// removed by each hit, floating upward with gentle drift and fading cleanly away.
// Always pointer-events: none so it never interferes with targeting or clicks.
var QoL_FloatingDamage = function()
{
	this.mContainer = null;
	this.mActive = [];
	this.mRecentByActor = {};
	this.mRafId = null;
	this.mCachedCenterX = 0;
	this.mCachedCenterY = 0;
	this.mCam = {
		camX: 0,
		camY: 0,
		zoom: 1.0,
		level: 0,
		uiScale: 1.0
	};
	this.mResizeHandler = null;
};

QoL_FloatingDamage.DURATION_MS = 1350;
QoL_FloatingDamage.STATUS_DURATION_MS = 1550;
QoL_FloatingDamage.MAX_ACTIVE = 36;
QoL_FloatingDamage.BOX_W = 160.0;
QoL_FloatingDamage.BOX_H = 72.0;
QoL_FloatingDamage.HALF_W = 80.0;
QoL_FloatingDamage.HALF_H = 36.0;
QoL_FloatingDamage.STATUS_BOX_W = 240.0;
QoL_FloatingDamage.STATUS_BOX_H = 44.0;
QoL_FloatingDamage.STATUS_HALF_W = 120.0;
QoL_FloatingDamage.STATUS_HALF_H = 22.0;

QoL_FloatingDamage.prototype.refreshCenter = function()
{
	var el = (this.mContainer !== null && this.mContainer.length > 0) ? this.mContainer[0] : null;
	var w = (el !== null && el.clientWidth > 0) ? el.clientWidth : 0;
	var h = (el !== null && el.clientHeight > 0) ? el.clientHeight : 0;
	if (!w || w <= 0)
		w = window.innerWidth || $(window).width() || 1280;
	if (!h || h <= 0)
		h = window.innerHeight || $(window).height() || 720;
	this.mCachedCenterX = w * 0.5;
	this.mCachedCenterY = h * 0.5;
};

QoL_FloatingDamage.prototype.create = function( _parentDiv )
{
	var self = this;
	this.mContainer = $('<div class="qol-floating-damage-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'z-index': '5000',
		'pointer-events': 'none'
	});
	_parentDiv.append(this.mContainer);
	this.refreshCenter();

	this.mResizeHandler = function()
	{
		self.refreshCenter();
	};
	$(window).on('resize.qolfd', this.mResizeHandler);
};

QoL_FloatingDamage.prototype.destroy = function()
{
	if (this.mResizeHandler !== null)
	{
		$(window).off('resize.qolfd', this.mResizeHandler);
		this.mResizeHandler = null;
	}
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_FloatingDamage.prototype.updateCamera = function( _cam )
{
	if (_cam === null || _cam === undefined)
		return;
	if (_cam.zoom !== undefined && _cam.zoom > 0)
	{
		this.mCam.camX = _cam.camX;
		this.mCam.camY = _cam.camY;
		this.mCam.zoom = _cam.zoom;
		this.mCam.level = _cam.level;
		this.mCam.uiScale = (_cam.uiScale > 0) ? _cam.uiScale : 1.0;
	}
};

QoL_FloatingDamage.prototype.spawn = function( _data )
{
	if (this.mContainer === null || _data === null || _data === undefined)
		return;

	var hpPct = (typeof _data.hpPct === 'number') ? Math.round(_data.hpPct) : 0;
	var armorPct = (typeof _data.armorPct === 'number') ? Math.round(_data.armorPct) : 0;
	if (hpPct <= 0 && armorPct <= 0)
		return;

	if (_data.zoom !== undefined && _data.zoom > 0)
	{
		this.mCam.camX = _data.camX;
		this.mCam.camY = _data.camY;
		this.mCam.zoom = _data.zoom;
		this.mCam.level = _data.camLevel;
		this.mCam.uiScale = (_data.uiScale > 0) ? _data.uiScale : 1.0;
	}
	this.refreshCenter();

	// Cap simultaneous popups to keep DOM light in huge battles
	while (this.mActive.length >= QoL_FloatingDamage.MAX_ACTIVE)
	{
		var oldest = this.mActive.shift();
		oldest.el.remove();
	}

	var now = Date.now();
	var aid = _data.actorId;
	var recent = this.mRecentByActor[aid];
	var slot = 0;
	if (recent !== undefined && (now - recent.time) < 420)
		slot = (recent.slot + 1) % 4;
	this.mRecentByActor[aid] = { time: now, slot: slot };

	// Stagger rapid multi-hit strikes (Split Man, Three-Headed Flail, consecutive attacks)
	var slotOffsetsX = [0, 26, -26, 14];
	var slotOffsetsY = [0, -14, -10, -24];
	var jitterX = (Math.random() - 0.5) * 14.0;
	var driftX = slotOffsetsX[slot] * 0.55 + (Math.random() - 0.5) * 26.0;
	var riseY = 58.0 + slot * 6.0 + Math.random() * 14.0;

	var isHead = (_data.isHead === true);
	var killed = (_data.killed === true);

	var wrap = $('<div class="qol-fd-popup no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: QoL_FloatingDamage.BOX_W + 'px',
		height: QoL_FloatingDamage.BOX_H + 'px',
		display: 'block',
		'-webkit-transform-origin': '0 0',
		'transform-origin': '0 0',
		'pointer-events': 'none'
	});
	if (killed)
		wrap.addClass('qol-fd-killed');

	var inner = $('<div class="qol-fd-inner no-pointer-events"/>');
	wrap.append(inner);

	if (armorPct > 0)
	{
		var armRow = $('<div class="qol-fd-row qol-fd-armor no-pointer-events"/>');
		var armIcon = $('<img class="qol-fd-icon no-pointer-events"/>')
			.attr('src', Path.GFX + (isHead ? 'ui/icons/armor_head.png' : 'ui/icons/armor_body.png'));
		var armVal = $('<span class="qol-fd-val no-pointer-events"/>').text('-' + armorPct + '%');
		armRow.append(armIcon);
		armRow.append(armVal);
		inner.append(armRow);
	}

	if (hpPct > 0)
	{
		var hpRow = $('<div class="qol-fd-row qol-fd-hp no-pointer-events"/>');
		if (killed)
			hpRow.addClass('qol-fd-lethal');
		var hpIcon = $('<img class="qol-fd-icon no-pointer-events"/>')
			.attr('src', Path.GFX + (killed ? 'ui/icons/kills.png' : 'ui/icons/health.png'));
		var hpVal = $('<span class="qol-fd-val no-pointer-events"/>').text('-' + hpPct + '%');
		hpRow.append(hpIcon);
		hpRow.append(hpVal);
		inner.append(hpRow);
	}

	this.mContainer.append(wrap);

	var item = {
		el: wrap,
		dom: wrap[0],
		wx: _data.wx,
		wy: _data.wy,
		tileLevel: (_data.tileLevel !== undefined && _data.tileLevel !== null) ? _data.tileLevel : 0,
		startTime: now,
		duration: killed ? (QoL_FloatingDamage.DURATION_MS + 200) : QoL_FloatingDamage.DURATION_MS,
		initOffX: slotOffsetsX[slot] + jitterX,
		initOffY: slotOffsetsY[slot],
		driftX: driftX,
		riseY: riseY,
		halfW: QoL_FloatingDamage.HALF_W,
		halfH: QoL_FloatingDamage.HALF_H
	};

	this.mActive.push(item);
	this.applyItemFrame(item, 0.0);
	this.ensureLoop();
};

QoL_FloatingDamage.prototype.spawnStatus = function( _data )
{
	if (this.mContainer === null || _data === null || _data === undefined)
		return;
	if (typeof _data.text !== 'string' || _data.text.length === 0)
		return;

	if (_data.zoom !== undefined && _data.zoom > 0)
	{
		this.mCam.camX = _data.camX;
		this.mCam.camY = _data.camY;
		this.mCam.zoom = _data.zoom;
		this.mCam.level = _data.camLevel;
		this.mCam.uiScale = (_data.uiScale > 0) ? _data.uiScale : 1.0;
	}
	this.refreshCenter();

	while (this.mActive.length >= QoL_FloatingDamage.MAX_ACTIVE)
	{
		var oldest = this.mActive.shift();
		oldest.el.remove();
	}

	var now = Date.now();
	var aid = _data.actorId;
	var recent = this.mRecentByActor[aid];
	var slot = 0;
	if (recent !== undefined && (now - recent.time) < 550)
		slot = (recent.slot + 1) % 4;
	this.mRecentByActor[aid] = { time: now, slot: slot };

	var slotOffsetsX = [0, 18, -18, 8];
	var slotOffsetsY = [-18, -36, -52, -68];
	var driftX = slotOffsetsX[slot] * 0.35 + (Math.random() - 0.5) * 14.0;
	var riseY = 52.0 + slot * 4.0;

	var kind = (typeof _data.kind === 'string' && _data.kind.length > 0) ? _data.kind : 'debuff';
	var wrap = $('<div class="qol-fd-popup qol-fd-status-popup no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: QoL_FloatingDamage.STATUS_BOX_W + 'px',
		height: QoL_FloatingDamage.STATUS_BOX_H + 'px',
		display: 'block',
		'-webkit-transform-origin': '0 0',
		'transform-origin': '0 0',
		'pointer-events': 'none'
	});

	var inner = $('<div class="qol-fd-inner no-pointer-events"/>');
	var row = $('<div class="qol-fd-row qol-fd-status-row qol-fd-kind-' + kind + ' no-pointer-events"/>');
	if (typeof _data.icon === 'string' && _data.icon.length > 0)
	{
		row.append($('<img class="qol-fd-status-icon no-pointer-events"/>').attr('src', Path.GFX + _data.icon));
	}
	row.append($('<span class="qol-fd-status-text no-pointer-events"/>').text(_data.text));
	inner.append(row);
	wrap.append(inner);
	this.mContainer.append(wrap);

	var item = {
		el: wrap,
		dom: wrap[0],
		wx: _data.wx,
		wy: _data.wy,
		tileLevel: (_data.tileLevel !== undefined && _data.tileLevel !== null) ? _data.tileLevel : 0,
		startTime: now,
		duration: QoL_FloatingDamage.STATUS_DURATION_MS,
		initOffX: slotOffsetsX[slot],
		initOffY: slotOffsetsY[slot],
		driftX: driftX,
		riseY: riseY,
		halfW: QoL_FloatingDamage.STATUS_HALF_W,
		halfH: QoL_FloatingDamage.STATUS_HALF_H
	};

	this.mActive.push(item);
	this.applyItemFrame(item, 0.0);
	this.ensureLoop();
};

QoL_FloatingDamage.prototype.applyItemFrame = function( _item, _t )
{
	var cam = this.mCam;
	var f = 1.0 / (cam.zoom * cam.uiScale);
	var baseX, baseY;

	if (_item.tileLevel > cam.level)
	{
		var levelDrop = (_item.tileLevel - cam.level) * 40.0;
		baseX = this.mCachedCenterX + (_item.wx - cam.camX) * f;
		baseY = this.mCachedCenterY + (cam.camY - _item.wy + levelDrop) * f - 24.0 / cam.uiScale;
	}
	else
	{
		baseX = this.mCachedCenterX + (_item.wx - cam.camX) * f;
		baseY = this.mCachedCenterY + (cam.camY - (_item.wy + 68.0)) * f;
	}

	var zoomScale = Math.max(0.72, Math.min(1.25, 1.0 / cam.zoom)) * (1.15 / cam.uiScale);

	// Smooth ease-out float upward with gentle horizontal arc
	var easeOut = 1.0 - Math.pow(1.0 - _t, 2.3);
	var dx = _item.initOffX * zoomScale + _item.driftX * zoomScale * _t;
	var dy = _item.initOffY * zoomScale - _item.riseY * zoomScale * easeOut;

	// Snappy pop-in scale bounce during first 14% of lifetime
	var popScale = 1.0;
	if (_t < 0.07)
		popScale = 0.72 + (_t / 0.07) * 0.46;
	else if (_t < 0.16)
		popScale = 1.18 - ((_t - 0.07) / 0.09) * 0.18;

	// Hold full opacity for first 62%, then smoothly fade out
	var opacity = 1.0;
	if (_t > 0.62)
		opacity = Math.max(0.0, 1.0 - (_t - 0.62) / 0.38);

	var totalScale = zoomScale * popScale;
	var sx = baseX + dx;
	var sy = baseY + dy;
	var tx = sx - _item.halfW * totalScale;
	var ty = sy - _item.halfH * totalScale;
	var tf = 'translate3d(' + tx.toFixed(1) + 'px,' + ty.toFixed(1) + 'px,0) scale(' + totalScale.toFixed(3) + ')';

	_item.dom.style.webkitTransform = tf;
	_item.dom.style.transform = tf;
	_item.dom.style.opacity = opacity.toFixed(3);
};

QoL_FloatingDamage.prototype.ensureLoop = function()
{
	if (this.mRafId !== null)
		return;

	var self = this;
	var tick = function()
	{
		self.mRafId = null;
		if (self.mActive.length === 0)
			return;

		var now = Date.now();
		var next = [];
		for (var i = 0; i < self.mActive.length; ++i)
		{
			var item = self.mActive[i];
			var t = (now - item.startTime) / item.duration;
			if (t >= 1.0)
			{
				item.el.remove();
			}
			else
			{
				self.applyItemFrame(item, Math.max(0.0, t));
				next.push(item);
			}
		}
		self.mActive = next;

		if (self.mActive.length > 0)
		{
			self.mRafId = setTimeout(tick, 16);
		}
	};

	this.mRafId = setTimeout(tick, 16);
};

QoL_FloatingDamage.prototype.clear = function()
{
	if (this.mRafId !== null)
	{
		clearTimeout(this.mRafId);
		this.mRafId = null;
	}
	for (var i = 0; i < this.mActive.length; ++i)
	{
		this.mActive[i].el.remove();
	}
	this.mActive = [];
	this.mRecentByActor = {};
};

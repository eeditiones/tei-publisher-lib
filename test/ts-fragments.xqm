xquery version "3.1";

module namespace tfrag="http://existsolutions.com/apps/tei-publisher-lib/ts-fragments";

declare namespace test="http://exist-db.org/xquery/xqsuite";
declare namespace tei="http://www.tei-c.org/ns/1.0";

import module namespace frag="http://www.tei-c.org/tei-simple/xquery/fragments" at "../content/fragments.xql";


(:~
 : Compact fixture modelled on skofjeloski-pasijon.xml: pbs in front/body/back
 : under a shared text ancestor, with nested structure around milestones.
 :)
declare variable $tfrag:doc :=
    <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <text>
            <front>
                <div xml:id="front.1">
                    <pb xml:id="front.pb1" n="1" facs="f1"/>
                    <p xml:id="front.p1">Front before second pb.</p>
                </div>
                <div xml:id="front.2">
                    <pb xml:id="front.pb2" n="2"/>
                    <p xml:id="front.p2">Front after second pb.</p>
                </div>
            </front>
            <body>
                <div xml:id="body.1">
                    <pb xml:id="body.pb1" n="3"/>
                    <p xml:id="body.p1">Body page three <hi>with nested</hi> content.</p>
                    <div xml:id="body.1.1">
                        <p xml:id="body.p2">Still on page three.</p>
                        <pb xml:id="body.pb2" n="4"/>
                        <p xml:id="body.p3">Body page four.</p>
                    </div>
                </div>
                <div xml:id="body.2">
                    <pb xml:id="body.pb3" n="5"/>
                    <p xml:id="body.p4">Last body page.</p>
                </div>
            </body>
            <back>
                <div xml:id="back.1">
                    <pb xml:id="back.pb1" n="6"/>
                    <p xml:id="back.p1">Back matter.</p>
                </div>
            </back>
        </text>
    </TEI>;

declare function tfrag:ids($nodes as node()*) as xs:string* {
    $nodes//@xml:id/string()
};

declare
    %test:assertTrue
function tfrag:chunk-between-adjacent-pbs() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'body.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:text, "div")
    let $ids := tfrag:ids($chunk)
    return
        $chunk/self::tei:div and
        $chunk/@xml:id = 'body.pb1' and
        $chunk/@n = '3' and
        exists($chunk/tei:text) and
        empty($chunk//tei:pb[@xml:id = 'body.pb1']) and
        'body.p1' = $ids and
        'body.p2' = $ids and
        not('body.pb2' = $ids) and
        not('body.p3' = $ids) and
        not('front.pb1' = $ids) and
        contains(string-join($chunk//text(), ''), 'with nested')
};

declare
    %test:assertTrue
function tfrag:chunk-excludes-both-endpoints-wraps-start-attrs() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'front.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:front, "div")
    let $ids := tfrag:ids($chunk)
    return
        $chunk/self::tei:div and
        $chunk/@xml:id = 'front.pb1' and
        $chunk/@n = '1' and
        $chunk/@facs = 'f1' and
        exists($chunk/tei:front) and
        empty($chunk//tei:pb) and
        'front.p1' = $ids and
        not('front.pb2' = $ids) and
        not('front.p2' = $ids)
};

declare
    %test:assertTrue
function tfrag:scope-limits-end-selection() as xs:boolean {
    (: Within front only: after front.pb2 there is no following pb in front,
       so the chunk runs to the end of front even though body.pb1 follows in the document. :)
    let $start := $tfrag:doc//tei:pb[@xml:id = 'front.pb2']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:front, "div")
    let $ids := tfrag:ids($chunk)
    return
        $chunk/self::tei:div and
        $chunk/@xml:id = 'front.pb2' and
        exists($chunk/tei:front) and
        empty($chunk//tei:pb[@xml:id = 'front.pb2']) and
        'front.p2' = $ids and
        not('body.pb1' = $ids) and
        not('body.p1' = $ids)
};

declare
    %test:assertTrue
function tfrag:last-milestone-uses-full-scope() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'back.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:text, "div")
    let $ids := tfrag:ids($chunk)
    return
        $chunk/self::tei:div and
        $chunk/@xml:id = 'back.pb1' and
        exists($chunk/tei:text) and
        empty($chunk//tei:pb[@xml:id = 'back.pb1']) and
        'back.p1' = $ids and
        not('body.pb3' = $ids)
};

declare
    %test:assertTrue
function tfrag:nested-ancestors-are-rebuilt() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'body.pb2']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:body, "div")
    return
        $chunk/self::tei:div/@xml:id = 'body.pb2' and
        exists($chunk/tei:body/tei:div[@xml:id = 'body.1']/tei:div[@xml:id = 'body.1.1']) and
        empty($chunk//tei:pb[@xml:id = 'body.pb2']) and
        exists($chunk//tei:p[@xml:id = 'body.p3']) and
        empty($chunk//tei:p[@xml:id = 'body.p4'])
};

declare
    %test:assertTrue
function tfrag:following-pb-across-divs-within-text() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'body.pb3']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:text, "div")
    let $ids := tfrag:ids($chunk)
    return
        $chunk/@xml:id = 'body.pb3' and
        empty($chunk//tei:pb[@xml:id = 'body.pb3']) and
        'body.p4' = $ids and
        not('back.pb1' = $ids) and
        not('back.p1' = $ids)
};

(:~
 : start/end share a deep LCA (body.1) under a wide scope (text). Result must still
 : be rooted at text via shallow ancestor wrap, without pulling front/back siblings.
 :)
declare
    %test:assertTrue
function tfrag:deep-lca-still-rooted-at-scope() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'body.pb1']
    let $scope := $start/ancestor::tei:text
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $scope, "div")
    return
        exists($chunk/tei:text/tei:body/tei:div[@xml:id = 'body.1']) and
        empty($chunk/tei:text/tei:front) and
        empty($chunk/tei:text/tei:back) and
        empty($chunk//tei:pb[@xml:id = 'body.pb1']) and
        empty($chunk//tei:pb[@xml:id = 'body.pb2']) and
        exists($chunk//tei:p[@xml:id = 'body.p1']) and
        exists($chunk//tei:p[@xml:id = 'body.p2']) and
        empty($chunk//tei:p[@xml:id = 'body.p3']) and
        (: LCA is body.1; shallow wrap must not invent sibling divs under body :)
        empty($chunk/tei:text/tei:body/tei:div[@xml:id = 'body.2'])
};

(:~
 : Default (no wrapper): start is included, result is rooted at scope, no attr-copy wrapper.
 :)
declare
    %test:assertTrue
function tfrag:default-includes-start-no-wrapper() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'body.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:text)
    let $ids := tfrag:ids($chunk)
    return
        $chunk/self::tei:text and
        empty($chunk/@xml:id) and
        exists($chunk//tei:pb[@xml:id = 'body.pb1']) and
        empty($chunk//tei:pb[@xml:id = 'body.pb2']) and
        'body.p1' = $ids and
        'body.p2' = $ids and
        not('body.p3' = $ids) and
        empty($chunk/tei:front) and
        empty($chunk/tei:back)
};

declare
    %test:assertTrue
function tfrag:default-includes-start-within-front() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'front.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:front)
    return
        $chunk/self::tei:front and
        exists($chunk//tei:pb[@xml:id = 'front.pb1']) and
        empty($chunk//tei:pb[@xml:id = 'front.pb2']) and
        exists($chunk//tei:p[@xml:id = 'front.p1']) and
        empty($chunk//tei:p[@xml:id = 'front.p2'])
};

declare
    %test:assertTrue
function tfrag:custom-wrapper-name() as xs:boolean {
    let $start := $tfrag:doc//tei:pb[@xml:id = 'front.pb1']
    let $chunk := frag:milestone-chunk($start, $tfrag:doc//tei:pb, $start/ancestor::tei:front, "ab")
    return
        $chunk/self::tei:ab and
        $chunk/@xml:id = 'front.pb1' and
        $chunk/@facs = 'f1' and
        exists($chunk/tei:front) and
        empty($chunk//tei:pb)
};

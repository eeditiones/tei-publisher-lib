(:
 :
 :  Copyright (C) 2026 e-editiones.org
 :
 :  This program is free software: you can redistribute it and/or modify
 :  it under the terms of the GNU General Public License as published by
 :  the Free Software Foundation, either version 3 of the License, or
 :  (at your option) any later version.
 :
 :  This program is distributed in the hope that it will be useful,
 :  but WITHOUT ANY WARRANTY; without even the implied warranty of
 :  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 :  GNU General Public License for more details.
 :
 :  You should have received a copy of the GNU General Public License
 :  along with this program.  If not, see <http://www.gnu.org/licenses/>.
 :)
xquery version "3.1";

(:~
 : Helpers for extracting well-formed XML fragments from a document, for use
 : from ODD parameter expressions (via the generated model:milestone-chunk wrapper).
 :
 : Based on the classic TEI wiki milestone-chunk algorithm and TEI Publisher's
 : nav:milestone-chunk implementation, to reconstruct the ancestor tree so the
 : result is a well-formed XML fragment with hierarchy and attributes preserved,
 : containing the content between two milestones.
 :
 : By default the start milestone is included (classic behaviour). Passing a
 : non-empty wrapper local name excludes the start milestone and wraps the
 : reconstructed tree in an element of that name (in the start node's namespace)
 : that copies the start node's attributes.
 :
 : @author Magdalena Turska
 :)
module namespace frag="http://www.tei-c.org/tei-simple/xquery/fragments";

(:~
 : Return a well-formed XML fragment spanning from `$start` up to (but not
 : including) the first node in `$milestones` that follows `$start` in document
 : order and lies within `$scope`.
 :
 : Default (no wrapper): `$start` is included; the result is the reconstructed
 : `$scope` fragment with no extra outer element.
 :
 : Typical ODD usage:
 : `model:milestone-chunk(., root(.)//pb, ./ancestor::text)`
 : (Prefer `root(.)//pb` over `//pb`: with a context item set via `!`, bare `//pb`
 : can be empty in eXist-db.)
 :
 : @param $start start milestone
 : @param $milestones candidate end nodes; the first in document order after `$start`
 :   and within `$scope` is used as the exclusive end. Milestones should be passed
 :   in document order (e.g. `root(.)//pb`).
 : @param $scope root of the subtree to return; if a sequence is passed, the first item
 :   is used
 : @return the reconstructed `$scope` fragment, or the empty sequence
 :)
declare function frag:milestone-chunk($start as node(), $milestones as node()*, $scope as node()*) as node()* {
    frag:milestone-chunk($start, $milestones, $scope, ())
};

(:~
 : Return a well-formed XML fragment spanning the content between `$start` and the
 : first following milestone within `$scope`.
 :
 : If `$wrapper` is empty or whitespace-only, `$start` is included and the result
 : is the reconstructed `$scope` fragment with no extra outer element.
 :
 : If `$wrapper` is a non-empty local name, `$start` is excluded and the fragment
 : is wrapped in an element of that name in `$start`'s namespace, with `$start/@*`
 : copied onto the wrapper. The end milestone is always excluded.
 :
 : Reconstruction walks from the lowest common ancestor of `$start` and `$end`
 : (or from `$scope` when there is no end), then shallow-wraps the ancestor chain
 : up to `$scope`. `$scope` is used only as a membership boundary for end
 : selection and as the public root of the returned fragment.
 :
 : Typical ODD usage (exclude start, no wraper):
 : `model:milestone-chunk(., root(.)//pb, ./ancestor::text)`
 :
 : @param $start start milestone
 : @param $milestones candidate end nodes; the first in document order after `$start`
 :   and within `$scope` is used as the exclusive end. Milestones should be passed
 :   in document order (e.g. `root(.)//pb`).
 : @param $scope root of the subtree to return; if a sequence is passed, the first item
 :   is used
 : @param $wrapper local name of an optional wrapper element; empty means include
 :   `$start` and do not wrap
 : @return the reconstructed fragment (optionally wrapped), or the empty sequence
 :)
declare function frag:milestone-chunk(
    $start as node(),
    $milestones as node()*,
    $scope as node()*,
    $wrapper as xs:string?
) as node()* {
    let $root := $scope[1]
    return
        if (empty($root)) then
            ()
        else
            let $wrap := normalize-space($wrapper)
            let $include-start := $wrap eq ""
            (: First following milestone that lies in the $root subtree — O(milestones × depth) :)
            let $end := ($milestones[. >> $start][. is $root or ancestor::*[. is $root]])[1]
            let $lca :=
                if (exists($end)) then
                    ($start/ancestor::* intersect $end/ancestor::*)[last()]
                else
                    ()
            let $walk-root :=
                if (exists($lca) and ($lca is $root or exists($lca/ancestor::*[. is $root]))) then
                    $lca
                else
                    $root
            let $fragment :=
                frag:milestone-chunk-wrap-to-scope(
                    frag:milestone-chunk-walk($start, $end, $walk-root, $include-start),
                    $walk-root,
                    $root
                )
            return
                if ($include-start) then
                    $fragment
                else
                    element { QName(namespace-uri($start), $wrap) } {
                        $start/@*,
                        $fragment
                    }
};

(:~
 : Shallow-wrap `$content` in empty copies of each ancestor from `$walk-root`
 : (exclusive) up to and including `$scope`. No sibling traversal.
 :)
declare %private function frag:milestone-chunk-wrap-to-scope(
    $content as node()*,
    $walk-root as node(),
    $scope as node()
) as node()* {
    if ($walk-root is $scope) then
        $content
    else
        (: Innermost-first: nearest ancestor of $walk-root up to $scope.
           Do not rely on ancestor:: axis order (eXist may return document order). :)
        let $chain := $walk-root/ancestor::*[. is $scope or ancestor::*[. is $scope]]
        let $inner-first :=
            for $a in $chain
            order by count($a/ancestor::*) descending
            return $a
        return
            frag:milestone-chunk-wrap-ancestors($content, $inner-first)
};

(:~
 : Fold `$ancestors` (nearest first) as successive element wrappers around `$content`.
 :)
declare %private function frag:milestone-chunk-wrap-ancestors(
    $content as node()*,
    $ancestors as element()*
) as node()* {
    if (empty($ancestors)) then
        $content
    else
        frag:milestone-chunk-wrap-ancestors(
            element { node-name($ancestors[1]) } {
                $ancestors[1]/@*,
                $content
            },
            subsequence($ancestors, 2)
        )
};

(:~
 : True if `$node` is a proper ancestor of `$ms1` and/or `$ms2`.
 : Uses ancestor walks from the milestones instead of scanning `$node/descendant::*`.
 : Deliberately false when `$node` is `$ms1` or `$ms2` themselves so endpoint
 : inclusion is controlled separately in the walk.
 :)
declare %private function frag:is-milestone-ancestor($node as element(), $ms1 as node(), $ms2 as node()?) as xs:boolean {
    exists(($ms1, $ms2)[ancestor::*[. is $node]])
};

(:~
 : Recursive worker: copy nodes between `$ms1` and `$ms2` while rebuilding ancestor
 : wrappers under `$node`. When `$include-start` is true, `$ms1` itself is kept;
 : otherwise it is omitted. `$ms2` is always omitted.
 :)
declare %private function frag:milestone-chunk-walk(
    $ms1 as node(),
    $ms2 as node()?,
    $node as node()*,
    $include-start as xs:boolean
) as node()* {
    typeswitch ($node)
        case element() return
            if ($node is $ms1) then
                if ($include-start) then
                    $node
                else
                    ()
            else if (frag:is-milestone-ancestor($node, $ms1, $ms2)) then
                element { node-name($node) } {
                    $node/@*,
                    for $child in $node/node()
                    return
                        frag:milestone-chunk-walk($ms1, $ms2, $child, $include-start)
                }
            else if ($node >> $ms1 and (empty($ms2) or $node << $ms2)) then
                $node
            else
                ()
        case attribute() return
            $node
        default return
            if ($node >> $ms1 and (empty($ms2) or $node << $ms2)) then
                $node
            else
                ()
};
